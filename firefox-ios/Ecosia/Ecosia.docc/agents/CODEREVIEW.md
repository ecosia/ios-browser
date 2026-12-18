# Code Review & PR Conventions

## Branches and PRs

- Branch off `main`, which holds production code.
- Branch names start with the engineer's initials and the ticket, e.g. `jd-mob-1234-feature-name`. Without a ticket, leave the ticket out.
- PR title: `[MOB-XXXX] {name of the feature}`
- Build the PR description from `PULL_REQUEST_TEMPLATE` at the repository root.

## Commits

- Split changes into separate, logical commits, without a trail of tiny fix-up commits.
- `hooks/prepare-commit-msg` prefixes the Jira ticket from the branch name. Don't add `[MOB-XXXX]` yourself.
- Leave `.gitignore` alone unless asked.
- Before asking for review: the project builds, lint passes (stop after 3 attempts per file and report), and CI checks are green.

## Reviewing

- Only raise points that need a change. Don't summarise what the PR does.
- Review only this PR's changes and what its description says it intends.
- If the PR touches UI listed in `firefox-ios/EcosiaTests/SnapshotTests/snapshot_coverage.json`, check that snapshot tests and `SnapshotArtifacts` references were updated, or that the author explained why not.
