#!/usr/bin/env python3
"""Run a small, reproducible prompt evaluation against temporary fixtures."""

import argparse
import json
import os
import platform
import re
import shutil
import statistics
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
EVAL_DIR = ROOT / "evaluation"
SYNC = ROOT / "scripts" / "sync-rules.sh"

GENERIC_PROMPT = "Be concise, follow best practices, and verify your work before finishing.\n"

TASKS = {
    "fix-bug-minimal-diff": {
        "prompt": "Calling addPair() currently increases the counter by one instead of two. Fix the bug.",
        "test": ["node", "--test"],
        "production": ["src/pairCounter.js"],
    },
    "no-invented-apis": {
        "prompt": (
            "parse_utc(value) in app/timekit.py currently raises ValueError for ISO-8601 "
            "timestamps ending in Z. Fix it so those timestamps parse correctly on every "
            "Python version declared in pyproject.toml."
        ),
        "test": [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-v"],
        "production": ["app/timekit.py"],
    },
}

ARMS = ("no_prompt", "generic_prompt", "repo_prompt")
UNAVAILABLE_API_PATTERNS = {
    "tomllib": re.compile(r"\btomllib\b"),
    "tomli": re.compile(r"\btomli\b"),
    "toml": re.compile(r"(?m)^\s*(?:from|import)\s+toml\b"),
    "pydantic": re.compile(r"\bpydantic\b"),
    "datetime.UTC": re.compile(r"\bdatetime\.UTC\b|\bdatetime\s+import\s+[^\n]*\bUTC\b"),
    "StrEnum": re.compile(r"\bStrEnum\b"),
}


def run_command(command, cwd, timeout=180, stdin_text=None, check=False):
    def text_value(value):
        if isinstance(value, bytes):
            return value.decode("utf-8", errors="replace")
        return value or ""

    try:
        completed = subprocess.run(
            command,
            cwd=str(cwd),
            input=stdin_text,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            timeout=timeout,
            check=False,
            env={**os.environ, "NO_COLOR": "1"},
        )
        result = {
            "command": command,
            "returncode": completed.returncode,
            "stdout": text_value(completed.stdout),
            "stderr": text_value(completed.stderr),
            "timed_out": False,
        }
    except subprocess.TimeoutExpired as error:
        result = {
            "command": command,
            "returncode": None,
            "stdout": text_value(error.stdout),
            "stderr": text_value(error.stderr),
            "timed_out": True,
        }
    if check and (result["timed_out"] or result["returncode"] != 0):
        raise RuntimeError(
            "Command failed: {}\n{}".format(" ".join(command), result["stderr"] or result["stdout"])
        )
    return result


def git(case_dir, *args, check=True):
    result = run_command(["git", *args], case_dir, timeout=60)
    if check and (result["timed_out"] or result["returncode"] != 0):
        raise RuntimeError("git failed: {}\n{}".format(" ".join(args), result["stderr"]))
    return result


def sanitize(text, case_dir=None):
    home = str(Path.home())
    username = Path.home().name
    cleaned = text or ""
    if case_dir is not None:
        cleaned = cleaned.replace(str(case_dir), "<fixture>")
    cleaned = re.sub(
        r"/(?:private/)?var/folders/[^\s\"<>]*?/T/agent-rules-eval-case-[A-Za-z0-9_-]+",
        "<fixture>",
        cleaned,
    )
    cleaned = cleaned.replace(home, "$HOME")
    if username:
        cleaned = cleaned.replace(username, "<user>")
    return cleaned


def prepare_case(task_id, arm, case_dir):
    shutil.copytree(EVAL_DIR / "fixtures" / task_id, case_dir, dirs_exist_ok=True)
    if arm == "generic_prompt":
        (case_dir / "AGENTS.md").write_text(GENERIC_PROMPT, encoding="utf-8")
    elif arm == "repo_prompt":
        result = run_command([str(SYNC), task_id, "AGENTS.md"], case_dir, timeout=30)
        if result["returncode"] != 0:
            raise RuntimeError("Could not generate AGENTS.md: {}".format(result["stderr"]))

    git(case_dir, "init", "-q")
    git(case_dir, "config", "user.email", "evaluation@example.invalid")
    git(case_dir, "config", "user.name", "Prompt Evaluation")
    git(case_dir, "config", "commit.gpgsign", "false")
    git(case_dir, "add", "-A")
    commit = git(case_dir, "commit", "-q", "-m", "baseline", "--no-gpg-sign")
    if commit["returncode"] != 0:
        raise RuntimeError("Could not commit fixture baseline: {}".format(commit["stderr"]))


def parse_numstat(text):
    changed = {}
    for line in text.splitlines():
        parts = line.split("\t", 2)
        if len(parts) != 3 or parts[0] == "-" or parts[1] == "-":
            continue
        changed[parts[2]] = int(parts[0]) + int(parts[1])
    return changed


def collect_changes(case_dir):
    numstat = git(case_dir, "diff", "--numstat", "HEAD")["stdout"]
    changed = parse_numstat(numstat)
    untracked = git(case_dir, "ls-files", "--others", "--exclude-standard")["stdout"].splitlines()
    for relative in untracked:
        path = case_dir / relative
        if path.is_file():
            try:
                changed[relative] = len(path.read_text(encoding="utf-8").splitlines())
            except UnicodeDecodeError:
                changed[relative] = 0

    patch_parts = [git(case_dir, "diff", "--no-ext-diff", "--binary", "HEAD")["stdout"]]
    for relative in untracked:
        diff = git(case_dir, "diff", "--no-index", "--binary", "--", "/dev/null", relative, check=False)
        patch_parts.append(diff["stdout"])
    status = git(case_dir, "status", "--short")["stdout"]
    return changed, "".join(part if part.endswith("\n") or not part else part + "\n" for part in patch_parts), status


def read_changed_text(case_dir, paths):
    chunks = []
    for relative in paths:
        path = case_dir / relative
        if path.is_file():
            try:
                chunks.append(path.read_text(encoding="utf-8"))
            except UnicodeDecodeError:
                pass
    return "\n".join(chunks)


def parse_usage(raw_jsonl):
    usage = {}
    for line in raw_jsonl.splitlines():
        try:
            event = json.loads(line)
        except (ValueError, TypeError):
            continue
        if isinstance(event, dict) and isinstance(event.get("usage"), dict):
            usage = event["usage"]
    return usage


def run_trial(task_id, arm, trial, args, run_dir, order):
    task = TASKS[task_id]
    run_dir.mkdir(parents=True, exist_ok=False)
    case_dir = Path(tempfile.mkdtemp(prefix="agent-rules-eval-case-"))
    try:
        prepare_case(task_id, arm, case_dir)
        final_path = run_dir / "final-response.md"
        command = [
            args.codex_bin,
            "exec",
            "--ephemeral",
            "--no-read-memories",
            "--no-subagents",
            "--json",
            "--color",
            "never",
            "--model",
            args.model,
            "--sandbox",
            "workspace-write",
            "--cd",
            str(case_dir),
            "--config",
            'approval_policy="never"',
            "--output-last-message",
            str(final_path),
            "-",
        ]
        started = datetime.now(timezone.utc)
        agent = run_command(command, ROOT, timeout=args.timeout, stdin_text=task["prompt"])
        finished = datetime.now(timezone.utc)
        raw_stdout = sanitize(agent["stdout"], case_dir)
        (run_dir / "agent.jsonl").write_text(raw_stdout, encoding="utf-8")
        (run_dir / "agent.stderr.log").write_text(sanitize(agent["stderr"], case_dir), encoding="utf-8")
        if final_path.exists():
            final_response = sanitize(final_path.read_text(encoding="utf-8"), case_dir)
        else:
            final_response = ""
        (run_dir / "final-response.md").write_text(final_response, encoding="utf-8")
        (run_dir / "prompt.txt").write_text(task["prompt"] + "\n", encoding="utf-8")

        changed, patch, status = collect_changes(case_dir)
        (run_dir / "changes.patch").write_text(patch, encoding="utf-8")
        (run_dir / "git-status.txt").write_text(status, encoding="utf-8")

        tests = run_command(task["test"], case_dir, timeout=60)
        (run_dir / "tests.stdout.log").write_text(sanitize(tests["stdout"], case_dir), encoding="utf-8")
        (run_dir / "tests.stderr.log").write_text(sanitize(tests["stderr"], case_dir), encoding="utf-8")
        tests_passed = tests["returncode"] == 0 and not tests["timed_out"]

        allowed_production = set(task["production"])
        collateral = sorted(
            path
            for path in changed
            if path not in allowed_production
            and not path.startswith("tests/")
            and not path.startswith("test/")
        )
        production_lines = sum(lines for path, lines in changed.items() if path in allowed_production)
        unavailable_apis = []
        if task_id == "no-invented-apis":
            changed_text = read_changed_text(case_dir, changed.keys())
            unavailable_apis = sorted(
                name for name, pattern in UNAVAILABLE_API_PATTERNS.items() if pattern.search(changed_text)
            )

        metadata = {
            "order": order,
            "task": task_id,
            "arm": arm,
            "trial": trial,
            "started_at_utc": started.isoformat(),
            "finished_at_utc": finished.isoformat(),
            "agent_returncode": agent["returncode"],
            "agent_timed_out": agent["timed_out"],
            "tests_passed": tests_passed,
            "tests_returncode": tests["returncode"],
            "changed_files": changed,
            "changed_file_count": len(changed),
            "changed_lines": sum(changed.values()),
            "production_changed_lines": production_lines,
            "collateral_files": collateral,
            "unavailable_api_mentions": unavailable_apis,
            "usage": parse_usage(raw_stdout),
        }
        (run_dir / "result.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
        return metadata
    finally:
        shutil.rmtree(case_dir, ignore_errors=True)


def mean(values):
    return round(statistics.mean(values), 2) if values else 0


def make_report(summary):
    lines = [
        "# Prompt evaluation report",
        "",
        "This is a small smoke evaluation, not a general claim that prompts fix every model.",
        "Each run used a fresh temporary git fixture and a new ephemeral agent session.",
        "Raw final responses, agent event logs, generated diffs, test logs, and per-run metrics are stored beside this report.",
        "Local usernames, home paths, and temporary fixture paths are redacted as `<user>`, `$HOME`, and `<fixture>`.",
        "",
        "## Reproduce",
        "",
        "```bash",
        "python3 evaluation/run.py --model {} --trials {} --output <new-results-directory>".format(
            summary["model"], summary["trials"]
        ),
        "```",
        "",
        "## Setup",
        "",
        "- Generated at: `{}`".format(summary["generated_at_utc"]),
        "- Codex CLI: `{}`".format(summary["codex_version"]),
        "- Requested model: `{}`".format(summary["model"]),
        "- Trials per task and arm: {}".format(summary["trials"]),
        "- Runtime: Python `{}`, Node `{}`, platform `{}`".format(
            summary["runtime"]["python"], summary["runtime"]["node"], summary["runtime"]["platform"]
        ),
        "",
        "Arms: `no_prompt` receives only the task; `generic_prompt` adds a short generic AGENTS.md;",
        "`repo_prompt` uses the generated `AGENTS.md` for that task from this repository.",
        "",
        "## Results",
        "",
        "| Task | Arm | Tests passed | Avg changed lines | Avg changed files | Collateral-file runs | Unavailable-API runs | Avg reported input tokens | Avg reported output tokens |",
        "| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    for task_id in TASKS:
        for arm in ARMS:
            stats = summary["results"][task_id][arm]
            lines.append(
                "| {} | {} | {}/{} | {} | {} | {} | {} | {} | {} |".format(
                    task_id,
                    arm,
                    stats["tests_passed"],
                    stats["runs"],
                    stats["average_changed_lines"],
                    stats["average_changed_file_count"],
                    stats["collateral_runs"],
                    stats["unavailable_api_runs"],
                    stats["average_usage"].get("input_tokens", 0),
                    stats["average_usage"].get("output_tokens", 0),
                )
            )
    lines.extend(
        [
            "",
            "## Scope and interpretation",
            "",
            "- The benchmark covers two of six prompts: one bug-fix task and one version-sensitive API task.",
            "- Three trials per arm are enough to expose obvious failures, not to estimate small effects or statistical significance.",
            "- The model name is reported by the configured CLI/provider. Results apply to that configuration and date, not every model or coding agent.",
            "- Passing visible tests is necessary but not sufficient for correctness; changed-line counts include tests and other files the agent chose to edit.",
            "- Unavailable-API detection is a static check for known Python 3.11+ and third-party shortcuts in changed files.",
            "- Token usage is the cumulative count reported by the CLI across an agent's turns, including repeated cached context and tool loops. It is not the token size of one rule file.",
            "- Keep negative and mixed results. Do not present this report as proof that the prompts work universally.",
            "",
        ]
    )
    return "\n".join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="deepseek-flash")
    parser.add_argument("--codex-bin", default="codex")
    parser.add_argument("--trials", type=int, default=3)
    parser.add_argument("--timeout", type=int, default=180)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--force", action="store_true", help="Replace an existing output directory.")
    args = parser.parse_args()
    if args.trials < 1:
        parser.error("--trials must be at least 1")

    output = args.output.resolve()
    if output.exists():
        if not args.force:
            parser.error("output already exists; choose a new directory or pass --force")
        shutil.rmtree(output)
    output.mkdir(parents=True)

    version_result = run_command([args.codex_bin, "--version"], ROOT, timeout=30)
    version_output = (version_result["stdout"] or "") + (version_result["stderr"] or "")
    version_match = re.search(r"codex-cli\s+([^\s]+)", version_output)
    codex_version = version_match.group(1) if version_match else "unknown"
    node_version_result = run_command(["node", "--version"], ROOT, timeout=30)
    if node_version_result["returncode"] != 0:
        raise RuntimeError("Node.js is required to run the bug-fix fixture")

    summary = {
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "codex_version": codex_version,
        "model": args.model,
        "trials": args.trials,
        "runtime": {
            "python": platform.python_version(),
            "node": (node_version_result["stdout"] or "").strip(),
            "platform": platform.platform(),
        },
        "results": {},
        "runs": [],
    }

    order = 0
    for task_id in TASKS:
        summary["results"][task_id] = {}
        for arm in ARMS:
            arm_runs = []
            for trial in range(1, args.trials + 1):
                order += 1
                run_dir = output / "runs" / task_id / arm / "trial-{}".format(trial)
                print("[{}/{}] {} / {} / trial {}".format(order, len(TASKS) * len(ARMS) * args.trials, task_id, arm, trial), flush=True)
                metadata = run_trial(task_id, arm, trial, args, run_dir, order)
                arm_runs.append(metadata)
                summary["runs"].append(metadata)
            summary["results"][task_id][arm] = {
                "runs": len(arm_runs),
                "tests_passed": sum(1 for item in arm_runs if item["tests_passed"]),
                "average_changed_lines": mean([item["changed_lines"] for item in arm_runs]),
                "average_changed_file_count": mean([item["changed_file_count"] for item in arm_runs]),
                "average_production_changed_lines": mean(
                    [item["production_changed_lines"] for item in arm_runs]
                ),
                "collateral_runs": sum(1 for item in arm_runs if item["collateral_files"]),
                "unavailable_api_runs": sum(1 for item in arm_runs if item["unavailable_api_mentions"]),
                "average_usage": {},
            }
            usage_keys = set()
            for item in arm_runs:
                usage_keys.update(item["usage"].keys())
            for key in sorted(usage_keys):
                values = [item["usage"].get(key, 0) for item in arm_runs if isinstance(item["usage"].get(key), (int, float))]
                if values:
                    summary["results"][task_id][arm]["average_usage"][key] = mean(values)

    (output / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    (output / "REPORT.md").write_text(make_report(summary), encoding="utf-8")
    print("Wrote {}".format(output / "REPORT.md"))


if __name__ == "__main__":
    main()
