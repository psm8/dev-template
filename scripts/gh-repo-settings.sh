#!/usr/bin/env bash
# One-shot GitHub settings for a repo made from this template: squash merges titled by the PR title
# (checked by pr-title.yml), merge commits for stacked PRs, branches deleted on merge, secret scanning with push protection, and branch
# protection on main that requires the CI jobs, and the issue labels of
# docs/agents/issue-tracker.md. Then lists the secrets the workflows use that the repo lacks.
# Usage: scripts/gh-repo-settings.sh [--dry-run]   (dry run prints the requests, no network)
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"

dry_run=false
[ "${1:-}" = --dry-run ] && dry_run=true

# The job ids in .github/workflows; renovate.yml runs on a schedule only and is not a check.
checks='["verify", "testcontainers", "docs", "gitleaks", "semantic"]'
merge='{
  "allow_squash_merge": true,
  "allow_merge_commit": true,
  "allow_rebase_merge": false,
  "squash_merge_commit_title": "PR_TITLE",
  "squash_merge_commit_message": "COMMIT_MESSAGES",
  "delete_branch_on_merge": true
}'
scanning='{"security_and_analysis": {"secret_scanning": {"status": "enabled"}, "secret_scanning_push_protection": {"status": "enabled"}}}'
protection='{
  "required_status_checks": {"strict": false, "contexts": '"$checks"'},
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null
}'
# name|color|description; GitHub creates wontfix itself. A template does not pass its labels on.
labels=(
  'needs-triage|fbca04|Needs a decision before work starts'
  'ready-for-agent|0e8a16|Triaged and ready for agent implementation'
  'ready-for-human|d93f0b|Needs the owner'
)
mapfile -t wanted < <(grep -ohE 'secrets\.[A-Z0-9_]+' .github/workflows/*.y*ml | sed 's/^secrets\.//' | grep -vx GITHUB_TOKEN | sort -u)

if $dry_run; then
  printf 'PATCH repos/{owner}/{repo}\n%s\nPATCH repos/{owner}/{repo}\n%s\nPUT repos/{owner}/{repo}/branches/main/protection\n%s\n' \
    "$merge" "$scanning" "$protection"
  printf 'label %s\n' "${labels[@]}"
  echo "secrets the workflows use: ${wanted[*]:-none} (not queried: dry run)"
  exit 0
fi

gh api -X PATCH 'repos/{owner}/{repo}' --input - <<<"$merge" >/dev/null
echo "merge settings applied"
# Private repos on a personal account may not offer these (GitHub plan); gitleaks still runs in CI and pre-commit.
if gh api -X PATCH 'repos/{owner}/{repo}' --input - <<<"$scanning" >/dev/null; then
  echo "secret scanning and push protection enabled"
else
  echo "WARN secret scanning not available for this repo (see the error above); gitleaks covers commits and CI" >&2
fi
if gh api -X PUT 'repos/{owner}/{repo}/branches/main/protection' --input - <<<"$protection" >/dev/null; then
  echo "branch protection on main: required checks $checks"
else
  echo "WARN branch protection not applied (see the error above; private repos need GitHub Pro)" >&2
fi

for label in "${labels[@]}"; do
  IFS='|' read -r name color description <<<"$label"
  gh label create "$name" --color "$color" --description "$description" --force
done
echo "issue labels created"

mapfile -t have < <(gh secret list --json name -q '.[].name')
mapfile -t missing < <(comm -23 <(printf '%s\n' "${wanted[@]}") <(printf '%s\n' "${have[@]}" | sort))
if [ ${#missing[@]} -gt 0 ]; then
  echo "secrets not set (gh secret set NAME):"
  printf '  %s\n' "${missing[@]}"
else
  echo "all workflow secrets are set"
fi
