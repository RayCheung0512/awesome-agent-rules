#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SYNC="$ROOT/scripts/sync-rules.sh"
TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/awesome-agent-rules-check.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT

total=0
failures=0
matrix_cases=0

pass() {
  total=$((total + 1))
}

fail() {
  failures=$((failures + 1))
  printf 'FAIL: %s\n' "$1" >&2
}

file_lines() {
  awk 'END { print NR + 0 }' "$1"
}

file_words() {
  wc -w < "$1" | tr -d '[:space:]'
}

assert_equal() {
  local label="$1"
  local actual="$2"
  local expected="$3"
  if [[ "$actual" == "$expected" ]]; then
    pass
  else
    fail "$label: expected '$expected', got '$actual'"
  fi
}

assert_budget() {
  local label="$1"
  local file="$2"
  local max_lines="$3"
  local max_words="$4"
  local lines words
  if [[ ! -f "$file" ]]; then
    fail "$label: generated file is missing: $file"
    return
  fi
  lines="$(file_lines "$file")"
  words="$(file_words "$file")"
  if (( lines > max_lines )); then
    fail "$label: $lines lines exceeds $max_lines ($file)"
  elif (( words > max_words )); then
    fail "$label: $words words exceeds $max_words ($file)"
  else
    pass
  fi
}

assert_cursor_rule() {
  local file="$1"
  local expected_always="$2"
  local kind="$3"
  local expect_globs="${4:-yes}"
  local label="$kind $file"
  local line always_line close_line blank_line

  if [[ ! -f "$file" ]]; then
    fail "$label: file is missing"
    return
  fi

  line="$(sed -n '1p' "$file")"
  assert_equal "$label frontmatter opening" "$line" "---"
  if grep -Eq '^description: "[^"].*"$' "$file"; then
    pass
  else
    fail "$label: missing quoted description"
  fi
  if [[ "$expect_globs" == "yes" ]]; then
    if grep -Eq '^globs: "[^"].*"$' "$file"; then
      pass
    else
      fail "$label: missing quoted globs"
    fi
    always_line=4
    close_line=5
    blank_line=6
  else
    if grep -q '^globs:' "$file"; then
      fail "$label: non-file rule must omit globs"
    else
      pass
    fi
    always_line=3
    close_line=4
    blank_line=5
  fi
  line="$(sed -n "${always_line}p" "$file")"
  assert_equal "$label alwaysApply value" "$line" "alwaysApply: $expected_always"
  line="$(sed -n "${close_line}p" "$file")"
  assert_equal "$label frontmatter closing" "$line" "---"
  line="$(sed -n "${blank_line}p" "$file")"
  assert_equal "$label blank line after frontmatter" "$line" ""
  if grep -Eq '^# .+' "$file"; then
    pass
  else
    fail "$label: missing Markdown title"
  fi

  if [[ "$kind" == "base" ]]; then
    assert_budget "$label" "$file" 20 180
  else
    assert_budget "$label" "$file" 35 320
  fi
}

task_globs_mode() {
  case "$1" in
    plan-before-editing|cut-token-waste) printf 'no' ;;
    *) printf 'yes' ;;
  esac
}

validate_markdown() {
  local directory="$1"
  local target="$2"
  local file="$directory/$target"
  assert_budget "Markdown $target" "$file" 49 600
  if [[ -f "$file" ]] && grep -q '^# Universal Agent Rules$' "$file"; then
    pass
  else
    fail "Markdown $target: missing universal base title"
  fi
}

run_sync() {
  local directory="$1"
  shift
  ( cd "$directory" && "$SYNC" "$@" ) >"$directory/sync.out" 2>"$directory/sync.err"
}

expect_sync_failure() {
  local label="$1"
  local directory="$2"
  local expected_message="$3"
  shift 3
  if run_sync "$directory" "$@"; then
    fail "$label: command unexpectedly succeeded"
  elif grep -q -- "$expected_message" "$directory/sync.err"; then
    pass
  else
    fail "$label: failed without expected diagnostic '$expected_message'"
    sed 's/^/  /' "$directory/sync.err" >&2 || true
  fi
}

prompts=()
while IFS= read -r name; do
  [[ -n "$name" ]] && prompts+=("$name")
done < <(find "$ROOT/prompts" -maxdepth 1 -type f -name '*.md' -exec basename {} .md \; | sort)

stacks=()
while IFS= read -r name; do
  [[ -n "$name" ]] && stacks+=("$name")
done < <(find "$ROOT/stacks" -maxdepth 1 -type f -name '*.md' -exec basename {} .md \; | sort)

targets=("CLAUDE.md" "AGENTS.md" ".cursor/rules")

if (( ${#prompts[@]} > 0 && ${#stacks[@]} > 0 )); then
  pass
else
  fail "expected at least one prompt and one stack"
fi

# Every prompt against every target.
for prompt in "${prompts[@]}"; do
  for target in "${targets[@]}"; do
    matrix_cases=$((matrix_cases + 1))
    directory="$TMP_ROOT/matrix/$matrix_cases"
    mkdir -p "$directory"
    if run_sync "$directory" "$prompt" "$target"; then
      pass
    else
      fail "prompt-only $prompt -> $target failed"
      sed 's/^/  /' "$directory/sync.err" >&2 || true
      continue
    fi
    if [[ "$target" == ".cursor/rules" ]]; then
      assert_cursor_rule "$directory/.cursor/rules/base.mdc" "true" "base"
      assert_cursor_rule "$directory/.cursor/rules/$prompt.mdc" "false" "task" "$(task_globs_mode "$prompt")"
      if [[ -e "$directory/.cursor/rules/project.mdc" ]]; then
        fail "prompt-only $prompt: unexpectedly wrote legacy project.mdc"
      else
        pass
      fi
    else
      validate_markdown "$directory" "$target"
    fi
  done
done

# Every prompt plus every stack against every target.
for prompt in "${prompts[@]}"; do
  for stack in "${stacks[@]}"; do
    for target in "${targets[@]}"; do
      matrix_cases=$((matrix_cases + 1))
      directory="$TMP_ROOT/matrix/$matrix_cases"
      mkdir -p "$directory"
      if run_sync "$directory" --stack "$stack" "$prompt" "$target"; then
        pass
      else
        fail "prompt+stack $prompt + $stack -> $target failed"
        sed 's/^/  /' "$directory/sync.err" >&2 || true
        continue
      fi
      if [[ "$target" == ".cursor/rules" ]]; then
        assert_cursor_rule "$directory/.cursor/rules/base.mdc" "true" "base"
        assert_cursor_rule "$directory/.cursor/rules/$prompt.mdc" "false" "task" "$(task_globs_mode "$prompt")"
        assert_cursor_rule "$directory/.cursor/rules/$stack.mdc" "false" "stack"
      else
        validate_markdown "$directory" "$target"
      fi
    done
  done
done

# Legacy stack-only form against every target.
for stack in "${stacks[@]}"; do
  for target in "${targets[@]}"; do
    matrix_cases=$((matrix_cases + 1))
    directory="$TMP_ROOT/matrix/$matrix_cases"
    mkdir -p "$directory"
    if run_sync "$directory" "$stack" "$target"; then
      pass
    else
      fail "legacy stack-only $stack -> $target failed"
      sed 's/^/  /' "$directory/sync.err" >&2 || true
      continue
    fi
    if [[ "$target" == ".cursor/rules" ]]; then
      assert_cursor_rule "$directory/.cursor/rules/base.mdc" "true" "base"
      assert_cursor_rule "$directory/.cursor/rules/$stack.mdc" "false" "stack"
    else
      validate_markdown "$directory" "$target"
    fi
  done
done

# Invalid inputs fail with a useful error.
directory="$TMP_ROOT/invalid-prompt"
mkdir -p "$directory"
expect_sync_failure "unknown prompt" "$directory" "Unknown prompt" unknown-prompt CLAUDE.md

directory="$TMP_ROOT/invalid-stack"
mkdir -p "$directory"
expect_sync_failure "unknown stack" "$directory" "Unknown stack" --stack unknown-stack fix-bug-minimal-diff CLAUDE.md

directory="$TMP_ROOT/invalid-target"
mkdir -p "$directory"
expect_sync_failure "unsupported target" "$directory" "Unsupported target" fix-bug-minimal-diff project.mdc

directory="$TMP_ROOT/invalid-name"
mkdir -p "$directory"
expect_sync_failure "invalid prompt name" "$directory" "lowercase letters" ../escape CLAUDE.md

directory="$TMP_ROOT/missing-stack-name"
mkdir -p "$directory"
expect_sync_failure "missing stack argument" "$directory" "--stack requires" --stack

# A differing Markdown target is backed up with a warning; an identical rerun is unchanged.
backup_case="$TMP_ROOT/backup-markdown"
mkdir -p "$backup_case"
printf 'custom project instructions\n' > "$backup_case/CLAUDE.md"
if run_sync "$backup_case" fix-bug-minimal-diff CLAUDE.md; then
  pass
else
  fail "Markdown backup run failed"
fi
if grep -q 'Warning: CLAUDE.md already exists and differs; it will be replaced. Backup saved to ' "$backup_case/sync.err"; then
  pass
else
  fail "Markdown overwrite did not emit an explicit backup warning"
fi
backup_file="$(find "$backup_case" -maxdepth 1 -type f -name 'CLAUDE.md.bak.*' | head -n 1)"
if [[ -n "$backup_file" ]] && grep -qx 'custom project instructions' "$backup_file"; then
  pass
else
  fail "Markdown backup missing or does not contain the original content"
fi
if grep -q '^# Universal Agent Rules$' "$backup_case/CLAUDE.md"; then
  pass
else
  fail "Markdown target was not replaced with generated rules"
fi
if run_sync "$backup_case" fix-bug-minimal-diff CLAUDE.md; then
  pass
else
  fail "identical Markdown rerun failed"
fi
assert_equal "identical rerun message" "$(cat "$backup_case/sync.out")" "Unchanged CLAUDE.md: base-universal + fix-bug-minimal-diff (32 lines)"
assert_equal "identical rerun backup count" "$(find "$backup_case" -maxdepth 1 -type f -name 'CLAUDE.md.bak.*' | wc -l | tr -d '[:space:]')" "1"

# Cursor backups preserve both replaced rules and unrelated custom rules.
cursor_case="$TMP_ROOT/backup-cursor"
mkdir -p "$cursor_case/.cursor/rules"
printf 'my base rule\n' > "$cursor_case/.cursor/rules/base.mdc"
printf 'my task rule\n' > "$cursor_case/.cursor/rules/fix-bug-minimal-diff.mdc"
printf 'unrelated custom rule\n' > "$cursor_case/.cursor/rules/custom.mdc"
if run_sync "$cursor_case" fix-bug-minimal-diff .cursor/rules; then
  pass
else
  fail "Cursor backup run failed"
fi
if [[ "$(grep -c 'Warning: .*already exists and differs; it will be replaced. Backup saved to ' "$cursor_case/sync.err")" == "2" ]]; then
  pass
else
  fail "Cursor replacement did not emit one explicit warning per differing generated rule"
fi
base_backup="$(find "$cursor_case/.cursor/rules" -maxdepth 1 -type f -name 'base.mdc.bak.*' | head -n 1)"
task_backup="$(find "$cursor_case/.cursor/rules" -maxdepth 1 -type f -name 'fix-bug-minimal-diff.mdc.bak.*' | head -n 1)"
if [[ -n "$base_backup" ]] && grep -qx 'my base rule' "$base_backup"; then
  pass
else
  fail "Cursor base backup missing or corrupt"
fi
if [[ -n "$task_backup" ]] && grep -qx 'my task rule' "$task_backup"; then
  pass
else
  fail "Cursor task backup missing or corrupt"
fi
assert_equal "unrelated Cursor rule preserved" "$(cat "$cursor_case/.cursor/rules/custom.mdc")" "unrelated custom rule"
assert_equal "unrelated Cursor rule backup count" "$(find "$cursor_case/.cursor/rules" -maxdepth 1 -type f -name 'custom.mdc.bak.*' | wc -l | tr -d '[:space:]')" "0"
assert_cursor_rule "$cursor_case/.cursor/rules/base.mdc" "true" "base"
assert_cursor_rule "$cursor_case/.cursor/rules/fix-bug-minimal-diff.mdc" "false" "task"

# Symlink targets are refused without touching the link destination.
symlink_case="$TMP_ROOT/symlink"
mkdir -p "$symlink_case"
printf 'do not touch\n' > "$symlink_case/real.md"
ln -s real.md "$symlink_case/CLAUDE.md"
expect_sync_failure "symlink target refusal" "$symlink_case" "Refusing to replace symlink" fix-bug-minimal-diff CLAUDE.md
assert_equal "symlink destination preserved" "$(cat "$symlink_case/real.md")" "do not touch"

# Budget fixtures prove rejection happens before writing.
fixture="$TMP_ROOT/budget-fixture"
mkdir -p "$fixture/prompts" "$fixture/stacks" "$fixture/scripts"
cp "$SYNC" "$fixture/scripts/sync-rules.sh"
awk 'BEGIN { for (i = 1; i <= 15; i++) print "base line " i }' > "$fixture/base-universal.md"
awk 'BEGIN { for (i = 1; i <= 34; i++) print "prompt line " i }' > "$fixture/prompts/line-boundary.md"
mkdir -p "$fixture/line-case"
if (
  cd "$fixture/line-case"
  if "$fixture/scripts/sync-rules.sh" line-boundary CLAUDE.md >out 2>err; then
    exit 1
  fi
  grep -q 'Merged CLAUDE.md is 50 lines; the budget is 49 lines.' err
); then
  pass
else
  fail "merged line budget did not reject 50 lines before writing"
fi
if [[ ! -e "$fixture/line-case/CLAUDE.md" ]]; then
  pass
else
  fail "over-budget Markdown target was written"
fi

awk 'BEGIN { for (i = 1; i <= 35; i++) print "prompt line " i }' > "$fixture/prompts/too-many-lines.md"
mkdir -p "$fixture/prompt-line-case"
if (
  cd "$fixture/prompt-line-case"
  if "$fixture/scripts/sync-rules.sh" too-many-lines CLAUDE.md >out 2>err; then
    exit 1
  fi
  grep -q "Prompt 'too-many-lines' is 35 lines; the budget is 34 lines." err
); then
  pass
else
  fail "prompt line budget did not reject 35 lines"
fi

awk 'BEGIN { for (i = 1; i <= 34; i++) print "one two three four five six seven eight nine" }' > "$fixture/prompts/too-many-words.md"
mkdir -p "$fixture/prompt-word-case"
if (
  cd "$fixture/prompt-word-case"
  if "$fixture/scripts/sync-rules.sh" too-many-words CLAUDE.md >out 2>err; then
    exit 1
  fi
  grep -q "Prompt 'too-many-words' is 306 words; the budget is 275 words." err
); then
  pass
else
  fail "prompt word budget did not reject 306 words"
fi

# Evaluation fixtures start red, and committed evidence parses as JSON.
if ( cd "$ROOT/evaluation/fixtures/fix-bug-minimal-diff" && node --test >/dev/null 2>&1 ); then
  fail "fix-bug-minimal-diff fixture unexpectedly passes before an agent runs"
else
  pass
fi
if python3 -B -c 'import sys; raise SystemExit(0 if sys.version_info < (3, 11) else 1)'; then
  if ( cd "$ROOT/evaluation/fixtures/no-invented-apis" && PYTHONDONTWRITEBYTECODE=1 python3 -B -m unittest discover -s tests >/dev/null 2>&1 ); then
    fail "no-invented-apis fixture unexpectedly passes before an agent runs on Python <3.11"
  else
    pass
  fi
else
  # Python 3.11+ natively accepts Z, so the Python 3.9 baseline precondition is not applicable.
  pass
fi
if python3 -B "$ROOT/evaluation/run.py" --help >/dev/null 2>&1; then
  pass
else
  fail "evaluation/run.py --help failed"
fi
if bash -n "$ROOT/scripts/build-release.sh"; then
  pass
else
  fail "scripts/build-release.sh has invalid shell syntax"
fi
if python3 -B - "$ROOT/evaluation/results/deepseek-flash-2026-12-28/summary.json" "$ROOT/evaluation/context-metrics.json" <<'PY'
import json
import sys

summary = json.load(open(sys.argv[1], encoding="utf-8"))
metrics = json.load(open(sys.argv[2], encoding="utf-8"))
assert summary["trials"] == 3
assert len(summary["runs"]) == 18
assert len(summary["results"]) == 2
assert metrics["encoding"] == "o200k_base"
assert metrics["tiktoken_version"] == "0.9.0"
PY
then
  pass
else
  fail "evaluation result or context metric JSON is incomplete"
fi
if python3 -B "$ROOT/evaluation/fingerprint.py" --check "$ROOT/evaluation/results/deepseek-flash-2026-12-28/summary.json" >/dev/null; then
  pass
else
  fail "committed evaluation evidence is stale: rules, fixtures, runner, CLI, or model configuration changed"
fi

# Repository text has no owner placeholders.
placeholder_pattern='YOUR_[A-Z]+'
while IFS= read -r -d '' file; do
  if grep -Eq "$placeholder_pattern" "$file"; then
    fail "leftover owner placeholder in ${file#$ROOT/}"
  else
    pass
  fi
done < <(find "$ROOT" -type f ! -path "$ROOT/.git/*" ! -path "$ROOT/evaluation/results/*" -print0)

# Relative Markdown links resolve from the containing file.
while IFS= read -r file; do
  links="$(grep -oE '\]\([^)]+\)' "$file" || true)"
  while IFS= read -r raw; do
    [[ -n "$raw" ]] || continue
    target="${raw#](}"
    target="${target%)}"
    case "$target" in
      http://*|https://*|mailto:*|\#*) continue ;;
    esac
    target="${target%%#*}"
    target="${target%%\?*}"
    [[ -n "$target" ]] || continue
    if [[ "$target" == /* ]]; then
      resolved="$ROOT$target"
    else
      resolved="$(dirname "$file")/$target"
    fi
    if [[ -e "$resolved" ]]; then
      pass
    else
      fail "broken relative link in ${file#$ROOT/}: $target"
    fi
  done <<< "$links"
done < <(find "$ROOT" -type f -name '*.md' ! -path "$ROOT/.git/*" ! -path "$ROOT/evaluation/results/*" | sort)

if (( failures > 0 )); then
  printf 'Rule checks failed: %s failure(s) across %s assertions and %s matrix cases.\n' "$failures" "$total" "$matrix_cases" >&2
  exit 1
fi

printf 'Rule checks passed: %s assertions, %s prompt/stack/target matrix cases, %s prompts, %s stacks.\n' "$total" "$matrix_cases" "${#prompts[@]}" "${#stacks[@]}"
