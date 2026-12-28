#!/usr/bin/env python3
"""Bind committed pilot evidence to the exact rules, fixtures, runner, and CLI."""

import argparse
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
INVOCATION = [
    "--ephemeral",
    "--no-read-memories",
    "--no-subagents",
    "--json",
    "--color",
    "never",
    "--sandbox",
    "workspace-write",
    'approval_policy="never"',
]


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def canonical_sha256(value):
    encoded = json.dumps(value, sort_keys=True, separators=(",", ":")).encode("utf-8")
    return hashlib.sha256(encoded).hexdigest()


def compute(summary, require_cli):
    sys.path.insert(0, str(ROOT / "evaluation"))
    import run as runner

    rules = {}
    for relative in ("base-universal.md", "prompts/fix-bug-minimal-diff.md", "prompts/no-invented-apis.md"):
        rules[relative] = sha256_file(ROOT / relative)
    fixtures = {}
    for task in ("fix-bug-minimal-diff", "no-invented-apis"):
        directory = ROOT / "evaluation" / "fixtures" / task
        for path in sorted(item for item in directory.rglob("*") if item.is_file()):
            relative = str(path.relative_to(ROOT))
            fixtures[relative] = sha256_file(path)
    executable = shutil.which("codex")
    version = summary["codex_version"]
    if executable:
        version_result = subprocess.run(
            [executable, "--version"], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=False
        )
        version_output = version_result.stdout or ""
        if version not in version_output:
            raise RuntimeError("installed Codex CLI version does not match the recorded pilot")
        codex_cli = {"version": version, "executable_sha256": sha256_file(executable)}
    elif require_cli:
        raise RuntimeError("codex executable is not available")
    else:
        recorded = summary.get("fingerprints", {}).get("codex_cli")
        if not isinstance(recorded, dict) or recorded.get("version") != version:
            raise RuntimeError("no recorded Codex CLI fingerprint is available")
        codex_cli = recorded
    model_definition = {
        "requested_model": summary["model"],
        "invocation": INVOCATION,
        "generic_prompt": runner.GENERIC_PROMPT,
        "task_prompts": {name: task["prompt"] for name, task in sorted(runner.TASKS.items())},
    }
    return {
        "algorithm": "sha256",
        "rules": rules,
        "fixtures": fixtures,
        "runner": {"evaluation/run.py": sha256_file(ROOT / "evaluation" / "run.py")},
        "codex_cli": codex_cli,
        "model_configuration": {
            "sha256": canonical_sha256(model_definition),
            "definition": model_definition,
        },
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("summary", type=Path)
    parser.add_argument("--update", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.update == args.check:
        parser.error("choose exactly one of --update or --check")
    summary = json.loads(args.summary.read_text(encoding="utf-8"))
    current = compute(summary, require_cli=args.update)
    if args.update:
        summary["fingerprints"] = current
        args.summary.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
        print("Recorded evidence fingerprints in {}".format(args.summary))
        return 0
    if summary.get("fingerprints") != current:
        print("Evaluation evidence is stale: rules, fixtures, runner, CLI, or model configuration changed.", file=sys.stderr)
        return 1
    print("Evaluation evidence fingerprints match.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
