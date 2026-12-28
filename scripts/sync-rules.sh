#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="RayCheung0512/awesome-agent-rules"
RAW_BASE="${AWESOME_AGENT_RULES_RAW_BASE:-${UNIVERSAL_AGENT_RULES_RAW_BASE:-https://raw.githubusercontent.com/$REPO_SLUG/main}}"
RAW_BASE="${RAW_BASE%/}"

# Line limits are hard caps. Word limits are tokenizer-independent proxies for
# context cost; they do not claim to be exact model token counts.
MAX_BASE_LINES=15
MAX_BASE_WORDS=175
MAX_PROMPT_LINES=34
MAX_PROMPT_WORDS=275
MAX_STACK_LINES=20
MAX_STACK_WORDS=180
MAX_MERGED_LINES=49
MAX_MERGED_WORDS=600
MAX_CURSOR_BASE_LINES=20
MAX_CURSOR_BASE_WORDS=180
MAX_CURSOR_RULE_LINES=35
MAX_CURSOR_RULE_WORDS=320

COMMON_CODE_GLOBS="**/*.c,**/*.cc,**/*.cpp,**/*.cxx,**/*.cs,**/*.dart,**/*.go,**/*.h,**/*.hh,**/*.hpp,**/*.hxx,**/*.java,**/*.js,**/*.jsx,**/*.kt,**/*.kts,**/*.lua,**/*.mjs,**/*.cjs,**/*.mts,**/*.cts,**/*.php,**/*.py,**/*.rb,**/*.rs,**/*.scala,**/*.sh,**/*.sql,**/*.svelte,**/*.swift,**/*.ts,**/*.tsx,**/*.vue"
CURSOR_GLOB_PRESET="${AWESOME_AGENT_RULES_GLOB_PRESET:-common}"
CURSOR_CUSTOM_GLOBS="${AWESOME_AGENT_RULES_CODE_GLOBS:-}"

configured_code_globs() {
  if [[ -n "$CURSOR_CUSTOM_GLOBS" ]]; then
    printf '%s' "$CURSOR_CUSTOM_GLOBS"
  elif [[ "$CURSOR_GLOB_PRESET" == "common" ]]; then
    printf '%s' "$COMMON_CODE_GLOBS"
  elif [[ "$CURSOR_GLOB_PRESET" == "all" ]]; then
    printf '%s' "**/*"
  else
    die "AWESOME_AGENT_RULES_GLOB_PRESET must be 'common' or 'all'."
  fi
}

usage() {
  cat <<'EOF'
Usage: scripts/sync-rules.sh [--stack <name>] <prompt> [target]

Write rules into the current project. Markdown targets receive one merged file.
The Cursor target receives separate always-on, task-scoped, and stack-scoped .mdc files.

Task prompts:
  fix-bug-minimal-diff  no-invented-apis      plan-before-editing
  refactor-safely       write-real-tests     cut-token-waste

Optional stacks:
  rust  python  typescript-react  swiftui  cpp

Targets:
  CLAUDE.md          Claude Code (default)
  AGENTS.md          Codex CLI and OpenCode
  .cursor/rules      Cursor: base.mdc + <prompt>.mdc [+ <stack>.mdc]

Examples:
  ./scripts/sync-rules.sh fix-bug-minimal-diff CLAUDE.md
  ./scripts/sync-rules.sh no-invented-apis AGENTS.md
  ./scripts/sync-rules.sh plan-before-editing .cursor/rules
  ./scripts/sync-rules.sh --stack rust no-invented-apis CLAUDE.md

Legacy stack-only form:
  ./scripts/sync-rules.sh rust AGENTS.md

Budgets (enforced before any write):
  base      <= 15 lines and 175 words
  prompt    <= 34 lines and 275 words
  stack     <= 20 lines and 180 words
  Markdown  <= 49 lines and 600 words merged
  Cursor    <= 20 lines/180 words for base.mdc; <= 35 lines/320 words per scoped rule

Overwrite and backup warning:
  A differing existing target is never replaced silently. This script first saves
  it as <target>.bak.XXXXXX, prints a warning with the backup path, and then writes
  the generated file. Identical files are left unchanged. Inspect every backup
  before deleting it. Symlink targets are refused.

Install warning:
  Prefer cloning this repository, inspecting this script, and running it locally.
  Remote mode refuses the mutable default main branch. Pin
  AWESOME_AGENT_RULES_RAW_BASE to a reviewed tag or full commit, or explicitly set
  AWESOME_AGENT_RULES_ALLOW_UNPINNED=1 for a one-off trial after accepting the risk.
EOF
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

warn() {
  printf 'Warning: %s\n' "$1" >&2
}

available_names() {
  local dir="$1"
  local names=""
  local candidate name
  for candidate in "$dir"/*.md; do
    [[ -f "$candidate" ]] || continue
    name="$(basename "$candidate" .md)"
    names="${names:+$names, }$name"
  done
  printf '%s' "$names"
}

file_lines() {
  awk 'END { print NR + 0 }' "$1"
}

file_words() {
  wc -w < "$1" | tr -d '[:space:]'
}

check_budget() {
  local label="$1"
  local file="$2"
  local max_lines="$3"
  local max_words="$4"
  local lines words
  lines="$(file_lines "$file")"
  words="$(file_words "$file")"
  if (( lines > max_lines )); then
    die "$label is $lines lines; the budget is $max_lines lines."
  fi
  if (( words > max_words )); then
    die "$label is $words words; the budget is $max_words words."
  fi
}

cursor_metadata() {
  local kind="$1"
  local name="$2"
  case "$kind:$name" in
    prompt:fix-bug-minimal-diff)
      rule_description="Fix reproduced bugs with the smallest proven diff"
      rule_globs="$(configured_code_globs)"
      ;;
    prompt:no-invented-apis)
      rule_description="Verify installed APIs and configuration before use"
      rule_globs="$(configured_code_globs),**/*.json,**/*.yaml,**/*.yml,**/*.toml,**/requirements*.txt"
      ;;
    prompt:plan-before-editing)
      rule_description="Plan and declare edit scope before touching files"
      rule_globs=""
      ;;
    prompt:refactor-safely)
      rule_description="Refactor without changing behavior or public contracts"
      rule_globs="$(configured_code_globs)"
      ;;
    prompt:write-real-tests)
      rule_description="Write tests that exercise real behavior and can fail"
      rule_globs="**/test/**,**/tests/**,**/__tests__/**,**/*.test.*,**/*.spec.*,**/*_test.*,**/*Test.*"
      ;;
    prompt:cut-token-waste)
      rule_description="Cut filler and context waste from agent responses"
      rule_globs=""
      ;;
    stack:rust)
      rule_description="Rust ownership, async safety, and verification rules"
      rule_globs="**/*.rs,Cargo.toml,Cargo.lock"
      ;;
    stack:python)
      rule_description="Python compatibility, typing, and runtime rules"
      rule_globs="**/*.py,pyproject.toml,requirements*.txt,setup.cfg,setup.py"
      ;;
    stack:typescript-react)
      rule_description="TypeScript and React correctness rules"
      rule_globs="**/*.ts,**/*.tsx,**/*.js,**/*.jsx,package.json"
      ;;
    stack:swiftui)
      rule_description="SwiftUI state, concurrency, and availability rules"
      rule_globs="**/*.swift,Package.swift,**/*.pbxproj"
      ;;
    stack:cpp)
      rule_description="C++ lifetime, undefined behavior, and tooling rules"
      rule_globs="**/*.c,**/*.cc,**/*.cpp,**/*.cxx,**/*.h,**/*.hh,**/*.hpp,**/*.hxx,CMakeLists.txt"
      ;;
    *)
      die "No Cursor metadata is defined for $kind '$name'."
      ;;
  esac
}

write_cursor_rule() {
  local destination="$1"
  local description="$2"
  local globs="$3"
  local always_apply="$4"
  local source="$5"
  printf '%s\n' \
    '---' \
    "description: \"$description\"" > "$destination"
  if [[ -n "$globs" ]]; then
    printf 'globs: "%s"\n' "$globs" >> "$destination"
  fi
  printf '%s\n' \
    "alwaysApply: $always_apply" \
    '---' \
    '' >> "$destination"
  cat "$source" >> "$destination"
}

install_output() {
  local source="$1"
  local destination="$2"
  local summary="$3"
  local lines backup
  lines="$(file_lines "$source")"

  if [[ -L "$destination" ]]; then
    die "Refusing to replace symlink '$destination'. Remove it or choose another target."
  fi

  if [[ -e "$destination" ]]; then
    if cmp -s "$source" "$destination"; then
      printf 'Unchanged %s: %s (%s lines)\n' "$destination" "$summary" "$lines"
      return
    fi
    backup="$(mktemp "${destination}.bak.XXXXXX")" || die "Could not allocate a backup path for '$destination'."
    cp "$destination" "$backup" || die "Could not back up '$destination'; nothing was overwritten."
    warn "$destination already exists and differs; it will be replaced. Backup saved to $backup. Inspect the backup before deleting it."
  fi

  mkdir -p "$(dirname "$destination")"
  cat "$source" > "$destination"
  printf 'Wrote %s: %s (%s lines)\n' "$destination" "$summary" "$lines"
}

case "${1:-}" in
  -h|--help)
    usage
    exit 0
    ;;
  --stack)
    (( $# >= 2 )) || die "--stack requires a stack name."
    stack="$2"
    shift 2
    ;;
  *)
    stack=""
    ;;
esac

if (( $# < 1 || $# > 2 )); then
  usage >&2
  exit 2
fi

prompt_name="$1"
target="${2:-CLAUDE.md}"

[[ "$prompt_name" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "Prompt names use lowercase letters, digits, and hyphens only."
[[ -z "$stack" || "$stack" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "Stack names use lowercase letters, digits, and hyphens only."

case "$target" in
  CLAUDE.md|AGENTS.md)
    target_kind="markdown"
    ;;
  .cursor/rules|.cursor/rules/)
    target=".cursor/rules"
    target_kind="cursor"
    ;;
  *) die "Unsupported target '$target'. Use CLAUDE.md, AGENTS.md, or .cursor/rules." ;;
esac

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/awesome-agent-rules.XXXXXX")"
cleanup() {
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

self_path="${BASH_SOURCE[0]:-}"
repo_root=""
if [[ -n "$self_path" && -f "$self_path" ]]; then
  script_dir="$(cd "$(dirname "$self_path")" && pwd)"
  if [[ -f "$script_dir/../base-universal.md" ]]; then
    repo_root="$(cd "$script_dir/.." && pwd)"
  fi
fi

stack_name="$stack"
prompt_file=""
stack_file=""

if [[ -n "$repo_root" ]]; then
  base_file="$repo_root/base-universal.md"
  prompt_candidate="$repo_root/prompts/$prompt_name.md"
  stack_candidate="$repo_root/stacks/$prompt_name.md"

  if [[ -f "$prompt_candidate" ]]; then
    prompt_file="$prompt_candidate"
  elif [[ -z "$stack_name" && -f "$stack_candidate" ]]; then
    stack_name="$prompt_name"
    stack_file="$stack_candidate"
  else
    die "Unknown prompt '$prompt_name'. Available prompts: $(available_names "$repo_root/prompts")."
  fi

  if [[ -n "$stack_name" && -z "$stack_file" ]]; then
    stack_file="$repo_root/stacks/$stack_name.md"
    if [[ ! -f "$stack_file" ]]; then
      die "Unknown stack '$stack_name'. Available stacks: $(available_names "$repo_root/stacks")."
    fi
  fi
else
  if [[ "${AWESOME_AGENT_RULES_ALLOW_UNPINNED:-0}" != "1" && "$RAW_BASE" == */main ]]; then
    die "Refusing unpinned remote mode on mutable main. Use an inspected clone, set AWESOME_AGENT_RULES_RAW_BASE to a reviewed tag or full commit, or explicitly opt in with AWESOME_AGENT_RULES_ALLOW_UNPINNED=1."
  fi
  warn "remote mode downloads rules from $RAW_BASE. Verify that pinned tag/commit and prefer an inspected clone."
  command -v curl >/dev/null 2>&1 || die "curl is required when this script runs outside a clone."
  base_file="$tmp_dir/base-universal.md"
  curl -fsSL "$RAW_BASE/base-universal.md" -o "$base_file" || die "Could not download the universal base."

  if curl -fsSL "$RAW_BASE/prompts/$prompt_name.md" -o "$tmp_dir/prompt.md" 2>/dev/null; then
    prompt_file="$tmp_dir/prompt.md"
  elif [[ -z "$stack_name" ]] && curl -fsSL "$RAW_BASE/stacks/$prompt_name.md" -o "$tmp_dir/stack.md" 2>/dev/null; then
    stack_name="$prompt_name"
    stack_file="$tmp_dir/stack.md"
  else
    die "Could not download prompt '$prompt_name'. Check the name and repository URL."
  fi

  if [[ -n "$stack_name" && -z "$stack_file" ]]; then
    stack_file="$tmp_dir/stack-$stack_name.md"
    curl -fsSL "$RAW_BASE/stacks/$stack_name.md" -o "$stack_file" || die "Could not download optional stack '$stack_name'."
  fi
fi

check_budget "base-universal.md" "$base_file" "$MAX_BASE_LINES" "$MAX_BASE_WORDS"
if [[ -n "$prompt_file" ]]; then
  check_budget "Prompt '$prompt_name'" "$prompt_file" "$MAX_PROMPT_LINES" "$MAX_PROMPT_WORDS"
fi
if [[ -n "$stack_file" ]]; then
  check_budget "Stack '$stack_name'" "$stack_file" "$MAX_STACK_LINES" "$MAX_STACK_WORDS"
fi

sources="base-universal"
if [[ -n "$prompt_file" ]]; then
  sources="$sources + $prompt_name"
fi
if [[ -n "$stack_name" ]]; then
  sources="$sources + stack:$stack_name"
fi

if [[ "$target_kind" == "markdown" ]]; then
  output_file="$tmp_dir/output.md"
  : > "$output_file"
  cat "$base_file" >> "$output_file"
  if [[ -n "$prompt_file" ]]; then
    printf '\n' >> "$output_file"
    cat "$prompt_file" >> "$output_file"
  fi
  if [[ -n "$stack_file" ]]; then
    printf '\n' >> "$output_file"
    cat "$stack_file" >> "$output_file"
  fi
  check_budget "Merged $target" "$output_file" "$MAX_MERGED_LINES" "$MAX_MERGED_WORDS"
  install_output "$output_file" "$target" "$sources"
else
  base_output="$tmp_dir/base.mdc"
  write_cursor_rule "$base_output" \
    "Universal rules for grounding and verifying every code change" \
    "**/*" \
    "true" \
    "$base_file"
  check_budget "Cursor base rule" "$base_output" "$MAX_CURSOR_BASE_LINES" "$MAX_CURSOR_BASE_WORDS"

  if [[ -n "$prompt_file" ]]; then
    cursor_metadata "prompt" "$prompt_name"
    task_output="$tmp_dir/task.mdc"
    write_cursor_rule "$task_output" "$rule_description" "$rule_globs" "false" "$prompt_file"
    check_budget "Cursor task rule '$prompt_name'" "$task_output" "$MAX_CURSOR_RULE_LINES" "$MAX_CURSOR_RULE_WORDS"
  fi

  if [[ -n "$stack_file" ]]; then
    cursor_metadata "stack" "$stack_name"
    stack_output="$tmp_dir/stack.mdc"
    write_cursor_rule "$stack_output" "$rule_description" "$rule_globs" "false" "$stack_file"
    check_budget "Cursor stack rule '$stack_name'" "$stack_output" "$MAX_CURSOR_RULE_LINES" "$MAX_CURSOR_RULE_WORDS"
  fi

  install_output "$base_output" "$target/base.mdc" "base-universal [always-on]"
  if [[ -n "$prompt_file" ]]; then
    install_output "$task_output" "$target/$prompt_name.mdc" "$prompt_name [task-scoped]"
  fi
  if [[ -n "$stack_file" ]]; then
    install_output "$stack_output" "$target/$stack_name.mdc" "stack:$stack_name [stack-scoped]"
  fi
fi
