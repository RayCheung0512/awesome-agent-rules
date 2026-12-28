#!/usr/bin/env python3
"""Measure generated rule sizes with a named tiktoken encoding."""

import argparse
import importlib.metadata
import json
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
SYNC = ROOT / "scripts" / "sync-rules.sh"
ENCODING = "o200k_base"


def names(directory):
    return sorted(path.stem for path in (ROOT / directory).glob("*.md"))


def size(path, encoder):
    text = path.read_text(encoding="utf-8")
    return {
        "lines": len(text.splitlines()),
        "words": len(text.split()),
        "tokens": len(encoder.encode(text, disallowed_special=())),
    }


def summarize(items):
    return {
        "cases": len(items),
        "min_lines": min(item["lines"] for item in items.values()),
        "max_lines": max(item["lines"] for item in items.values()),
        "min_words": min(item["words"] for item in items.values()),
        "max_words": max(item["words"] for item in items.values()),
        "min_tokens": min(item["tokens"] for item in items.values()),
        "max_tokens": max(item["tokens"] for item in items.values()),
    }


def generated_sizes(encoder):
    prompt_names = names("prompts")
    stack_names = names("stacks")
    with tempfile.TemporaryDirectory(prefix="agent-rules-tokens-") as directory:
        work = Path(directory)

        markdown_prompt = {}
        for prompt in prompt_names:
            result = subprocess.run(
                [str(SYNC), prompt, "CLAUDE.md"],
                cwd=directory,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
            if result.returncode != 0:
                raise RuntimeError(result.stderr)
            markdown_prompt[prompt] = size(work / "CLAUDE.md", encoder)

        markdown_with_stack = {}
        for prompt in prompt_names:
            for stack in stack_names:
                result = subprocess.run(
                    [str(SYNC), "--stack", stack, prompt, "CLAUDE.md"],
                    cwd=directory,
                    text=True,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    check=False,
                )
                if result.returncode != 0:
                    raise RuntimeError(result.stderr)
                markdown_with_stack["{} + {}".format(prompt, stack)] = size(work / "CLAUDE.md", encoder)

        cursor_tasks = {}
        cursor_base = None
        for prompt in prompt_names:
            result = subprocess.run(
                [str(SYNC), prompt, ".cursor/rules"],
                cwd=directory,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
            if result.returncode != 0:
                raise RuntimeError(result.stderr)
            cursor_base = size(work / ".cursor/rules/base.mdc", encoder)
            cursor_tasks[prompt] = size(work / ".cursor/rules/{}.mdc".format(prompt), encoder)

        cursor_stacks = {}
        for stack in stack_names:
            result = subprocess.run(
                [str(SYNC), stack, ".cursor/rules"],
                cwd=directory,
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                check=False,
            )
            if result.returncode != 0:
                raise RuntimeError(result.stderr)
            cursor_stacks[stack] = size(work / ".cursor/rules/{}.mdc".format(stack), encoder)

    return {
        "markdown_base_plus_prompt": {
            "summary": summarize(markdown_prompt),
            "items": markdown_prompt,
        },
        "markdown_base_plus_prompt_plus_stack": {
            "summary": summarize(markdown_with_stack),
            "items": markdown_with_stack,
        },
        "cursor_base": cursor_base,
        "cursor_task_rules": {
            "summary": summarize(cursor_tasks),
            "items": cursor_tasks,
        },
        "cursor_stack_rules": {
            "summary": summarize(cursor_stacks),
            "items": cursor_stacks,
        },
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, help="Write metrics as formatted JSON.")
    parser.add_argument("--check", type=Path, help="Fail if measurements differ from this JSON file.")
    args = parser.parse_args()

    try:
        import tiktoken
    except ImportError:
        print("Install the pinned optional dependency: python3 -m pip install tiktoken==0.9.0", file=sys.stderr)
        return 2

    package_version = importlib.metadata.version("tiktoken")
    encoder = tiktoken.get_encoding(ENCODING)
    source = {
        "base-universal.md": size(ROOT / "base-universal.md", encoder),
        "prompts": {},
        "stacks": {},
    }
    for prompt in names("prompts"):
        source["prompts"][prompt] = size(ROOT / "prompts" / "{}.md".format(prompt), encoder)
    for stack in names("stacks"):
        source["stacks"][stack] = size(ROOT / "stacks" / "{}.md".format(stack), encoder)

    metrics = {
        "encoding": ENCODING,
        "tiktoken_version": package_version,
        "note": "Counts are tokenizer-specific measurements, not exact token limits for every model.",
        "source": source,
        "generated": generated_sizes(encoder),
    }
    generated = metrics["generated"]
    tasks = generated["cursor_task_rules"]["items"]
    stacks = generated["cursor_stack_rules"]["items"]
    max_task_name = max(tasks, key=lambda name: tasks[name]["tokens"])
    max_stack_name = max(stacks, key=lambda name: stacks[name]["tokens"])
    always_on = generated["cursor_base"]["tokens"]
    max_task = tasks[max_task_name]["tokens"]
    max_stack = stacks[max_stack_name]["tokens"]
    worst_scoped = max_task + max_stack
    metrics["active_context"] = {
        "model": "Cursor rules with automatic attachment (o200k_base proxy)",
        "always_on_cursor_tokens": always_on,
        "max_scoped_task": {"name": max_task_name, "tokens": max_task},
        "max_scoped_stack": {"name": max_stack_name, "tokens": max_stack},
        "worst_case_scoped_tokens": worst_scoped,
        "worst_case_active_tokens": always_on + worst_scoped,
    }
    metrics["budgets"] = {
        "always_on_tokens": 220,
        "scoped_task_tokens": 525,
        "scoped_stack_tokens": 320,
        "worst_case_scoped_tokens": 850,
        "worst_case_active_tokens": 1050,
    }
    context = metrics["active_context"]
    budgets = metrics["budgets"]
    violations = []
    if context["always_on_cursor_tokens"] > budgets["always_on_tokens"]:
        violations.append("always-on Cursor base exceeds token budget")
    if max_task > budgets["scoped_task_tokens"]:
        violations.append("largest scoped task rule exceeds token budget")
    if max_stack > budgets["scoped_stack_tokens"]:
        violations.append("largest scoped stack rule exceeds token budget")
    if worst_scoped > budgets["worst_case_scoped_tokens"]:
        violations.append("worst-case task plus stack rules exceed scoped token budget")
    if context["worst_case_active_tokens"] > budgets["worst_case_active_tokens"]:
        violations.append("worst-case active Cursor context exceeds token budget")
    if violations:
        print("Active-context token budget failure: " + "; ".join(violations), file=sys.stderr)
        print(json.dumps(context, indent=2, sort_keys=True), file=sys.stderr)
        return 1
    rendered = json.dumps(metrics, indent=2, sort_keys=True) + "\n"

    if args.check:
        expected = args.check.read_text(encoding="utf-8")
        if expected != rendered:
            print("Token metrics differ from {}. Regenerate with --output.".format(args.check), file=sys.stderr)
            return 1
        print("Token metrics match {} ({}; tiktoken {}).".format(args.check, ENCODING, package_version))
        return 0

    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(rendered, encoding="utf-8")
        print("Wrote {}".format(args.output))
    else:
        print(rendered, end="")
    return 0


if __name__ == "__main__":
    sys.exit(main())
