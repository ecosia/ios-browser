#!/usr/bin/env bash
# Publishes an Implementer run: pushes its commits, opens or updates the PR, and reports on the
# Agent Ticket (the GitHub issue).
# Runs in agent_implement.yml's publish job from the default branch's checkout, so nothing the agent
# wrote runs here. Expects:
#   IN            directory with spec.md, ticket.json (issue.py), and from the implement job result.json and
#                 changes.bundle (when it committed)
#   MODE          new | fix
#   KEY BRANCH BASE PR REASON ROUND RUN_URL IMPLEMENT_RESULT
#   GH_TOKEN      the Ecosia Agents app token (so pushes, PRs and labels trigger workflows)
#   JIRA_SITE_URL optional, only for links to the Jira ticket
set -euo pipefail

S="$(cd "$(dirname "$0")" && pwd)"
ISSUE=$(jq -r .number "$IN/ticket.json")
OWNER=$(jq -r '.owner // empty' "$IN/ticket.json")
note() { printf '%s%s\n' "${OWNER:+@$OWNER }" "$1" > "$IN/note.md"; }
pr_comment() { gh pr comment "$PR" --repo "$GITHUB_REPOSITORY" --body-file "$1"; }

stop_ticket() {  # new mode: hand the Agent Ticket back to a human
  gh issue comment "$ISSUE" --repo "$GITHUB_REPOSITORY" --body-file "$1"
  gh issue edit "$ISSUE" --repo "$GITHUB_REPOSITORY" --remove-label ready-for-agent --add-label agent-needs-input
}

stop_pr() {  # fix mode: hand the PR to a human, and ping the ticket's owner there
  gh pr edit "$PR" --repo "$GITHUB_REPOSITORY" --add-label agent-stuck
  if [ -n "$OWNER" ] && ! grep -qF "@$OWNER" "$1"; then
    printf '\n@%s the agents stopped and need a human.\n' "$OWNER" >> "$1"
  fi
  pr_comment "$1"
}

if [ "$IMPLEMENT_RESULT" != "success" ] || [ ! -f "$IN/result.json" ]; then
  note "The Implementer agent failed to finish ($RUN_URL). A human needs to look at the run."
  if [ "$MODE" = new ]; then stop_ticket "$IN/note.md"; else stop_pr "$IN/note.md"; fi
  exit 0
fi

status=$(jq -r .status "$IN/result.json")
tip="$BASE"
commits=0
if [ -f "$IN/changes.bundle" ]; then
  git bundle verify "$IN/changes.bundle" >/dev/null
  git fetch --quiet "$IN/changes.bundle" "refs/heads/$BRANCH:refs/agent/tip"
  tip=$(git rev-parse refs/agent/tip)
  commits=$(git rev-list --count "$BASE..$tip")
fi

if [ "$commits" -gt 0 ] && ! python3 "$S/guardrails.py" "$BASE" "$tip" > "$IN/violations.txt"; then
  {
    echo "The Implementer changed files that only humans may change, so nothing was pushed ($RUN_URL):"
    echo
    sed 's/^/- /' "$IN/violations.txt"
  } > "$IN/note.md"
  if [ "$MODE" = new ]; then stop_ticket "$IN/note.md"; else stop_pr "$IN/note.md"; fi
  exit 0
fi

push() {
  git push --quiet "https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "$tip:refs/heads/$BRANCH"
}

if [ "$MODE" = new ]; then
  if [ "$status" = needs_input ] || [ "$commits" -eq 0 ]; then
    python3 "$S/render.py" needs-input "$IN/result.json" ${OWNER:+--mention "$OWNER"} > "$IN/note.md"
    stop_ticket "$IN/note.md"
    exit 0
  fi
  # From the push on, a failure must reach the ticket: a pushed branch with no PR would refuse
  # every later run for this ticket.
  trap 'note "Publishing failed after the branch was pushed: $RUN_URL. Delete the branch agent/… to retry."; stop_ticket "$IN/note.md"' ERR
  push
  python3 "$S/render.py" pr-body "$IN/result.json" --ticket "$IN/ticket.json" ${JIRA_SITE_URL:+--jira-url "$JIRA_SITE_URL"} > "$IN/body.md"
  title="[$KEY] $(jq -r .summary "$IN/ticket.json")"
  url=$(gh pr create --repo "$GITHUB_REPOSITORY" --draft --base main --head "$BRANCH" \
    --title "${title:0:240}" --body-file "$IN/body.md")
  gh issue edit "$ISSUE" --repo "$GITHUB_REPOSITORY" --remove-label ready-for-agent
  trap - ERR
  echo "Opened $url" >> "$GITHUB_STEP_SUMMARY"
  exit 0
fi

# Fix mode.
if [ "$commits" -gt 0 ]; then
  if ! push; then
    note "The Implementer's fixes could not be pushed: the branch moved while it worked ($RUN_URL)."
    stop_pr "$IN/note.md"
    exit 0
  fi
  labels=$(gh pr view "$PR" --repo "$GITHUB_REPOSITORY" --json labels,isDraft)
  if jq -e '.labels | map(.name) | index("ready-for-human-review")' <<<"$labels" >/dev/null; then
    gh pr edit "$PR" --repo "$GITHUB_REPOSITORY" --remove-label ready-for-human-review
  fi
  if [ "$(jq -r .isDraft <<<"$labels")" = false ]; then
    gh pr ready "$PR" --repo "$GITHUB_REPOSITORY" --undo
  fi
fi
snapshots=$(jq -r '.needs_snapshot_record // false' "$IN/result.json")
if [ "$snapshots" = true ]; then
  gh pr edit "$PR" --repo "$GITHUB_REPOSITORY" --add-label needs-snapshot-record
fi

python3 "$S/render.py" fix "$IN/result.json" --round "$ROUND" > "$IN/comment.md"
if [ "$status" = needs_input ]; then
  python3 "$S/render.py" needs-input "$IN/result.json" --on-pr >> "$IN/comment.md"
  stop_pr "$IN/comment.md"
elif [ "$commits" -eq 0 ] && [ "$REASON" = review ] && [ "$snapshots" != true ]; then
  # Blocking Findings with no change would loop forever.
  printf '\nThe Implementer made no changes although Findings were blocking.\n' >> "$IN/comment.md"
  stop_pr "$IN/comment.md"
else
  pr_comment "$IN/comment.md"
fi
