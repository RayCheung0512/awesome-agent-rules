#!/usr/bin/env bash
set -euo pipefail

REPO="RayCheung0512/awesome-agent-rules"
BRANCH="main"
MODE="${1:---dry-run}"

usage() {
  cat <<'EOF'
Usage: scripts/configure-github.sh [--dry-run|--apply]

Requires GitHub CLI authentication with admin access to the repository.
--dry-run prints the API payloads without changing GitHub.
--apply configures repository automation and protected main branch settings.
EOF
}

die() {
  printf 'Error: %s\n' "$1" >&2
  exit 1
}

if [[ "$MODE" == "-h" || "$MODE" == "--help" ]]; then
  usage
  exit 0
fi
[[ "$MODE" == "--dry-run" || "$MODE" == "--apply" ]] || {
  usage >&2
  exit 2
}

repo_settings="$(mktemp "${TMPDIR:-/tmp}/awesome-agent-rules-repo.XXXXXX")"
protection="$(mktemp "${TMPDIR:-/tmp}/awesome-agent-rules-protection.XXXXXX")"
cleanup() {
  rm -f "$repo_settings" "$protection"
}
trap cleanup EXIT

cat > "$repo_settings" <<'JSON'
{
  "allow_auto_merge": true,
  "allow_squash_merge": true,
  "allow_merge_commit": false,
  "allow_rebase_merge": false,
  "allow_update_branch": true,
  "delete_branch_on_merge": true
}
JSON

cat > "$protection" <<'JSON'
{
  "required_status_checks": {
    "strict": true,
    "contexts": [
      "Validate rules and generated outputs",
      "CodeQL analysis",
      "Dependency review",
      "Validate PR title"
    ]
  },
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "dismiss_stale_reviews": true,
    "require_code_owner_reviews": false,
    "required_approving_review_count": 0,
    "require_last_push_approval": false
  },
  "restrictions": null,
  "required_linear_history": true,
  "allow_force_pushes": false,
  "allow_deletions": false,
  "block_creations": false,
  "required_conversation_resolution": true,
  "lock_branch": false,
  "allow_fork_syncing": false
}
JSON

if [[ "$MODE" == "--dry-run" ]]; then
  printf 'Repository settings for %s:\n' "$REPO"
  cat "$repo_settings"
  printf '\nProtection for %s/%s:\n' "$REPO" "$BRANCH"
  cat "$protection"
  exit 0
fi

command -v gh >/dev/null 2>&1 || die "GitHub CLI (gh) is required for --apply."
gh auth status >/dev/null 2>&1 || die "Run 'gh auth login' with admin access first."
gh api user >/dev/null 2>&1 || die "GitHub authentication is not usable."

gh api --method PATCH "repos/$REPO" --input "$repo_settings" >/dev/null
gh api --method PUT "repos/$REPO/vulnerability-alerts" >/dev/null
gh api --method PUT "repos/$REPO/automated-security-fixes" >/dev/null
gh api --method PUT "repos/$REPO/branches/$BRANCH/protection" --input "$protection" >/dev/null

printf 'Enabled auto-merge, squash-only merging, branch cleanup, vulnerability alerts, and automated security fixes.\n'
printf 'Protected %s/%s: pull requests required, four status checks required, admins enforced, linear history, no force pushes or deletion.\n' "$REPO" "$BRANCH"
