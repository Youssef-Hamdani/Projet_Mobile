#!/usr/bin/env bash
# Dispatch, follow, display any compiler/test failure, and retrieve screenshots.
set -euo pipefail

repo="${1:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
screenshots="${SCREENSHOTS:-true}"
mkdir -p ci-artifacts

known_runs="$(gh run list --repo "$repo" --workflow "iOS CI" --limit 100 --json databaseId --jq '.[].databaseId')"
gh workflow run "iOS CI" --repo "$repo" -f "capture_screenshots=$screenshots"
run_id=""
for _ in {1..12}; do
  while IFS= read -r candidate; do
    [[ -z "$candidate" ]] && continue
    if ! grep -Fxq "$candidate" <<< "$known_runs"; then
      run_id="$candidate"
      break 2
    fi
  done < <(gh run list --repo "$repo" --workflow "iOS CI" --limit 10 --json databaseId --jq '.[].databaseId')
  sleep 2
done
test -n "$run_id"
echo "Following run $run_id"

until gh run watch "$run_id" --repo "$repo" --exit-status; do
  status="$(gh run view "$run_id" --repo "$repo" --json status --jq .status 2>/dev/null || true)"
  [[ "$status" == "completed" ]] && break
  sleep 3
done
if [[ "$(gh run view "$run_id" --repo "$repo" --json conclusion --jq .conclusion)" != "success" ]]; then
  gh run view "$run_id" --repo "$repo" --log-failed
  exit 1
fi

if [[ "$screenshots" == "true" ]]; then
  gh run download "$run_id" --repo "$repo" --name "journal-screenshots-$run_id" --dir "ci-artifacts/$run_id"
  find "ci-artifacts/$run_id" -type f -name '*.png' -print
fi
