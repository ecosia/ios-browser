# EcosiaAgents

The agentic delivery pipeline: an iOS ticket handed to AI agents becomes a pull request on `main`, reviewed by agents and finally by a human. Nothing in this folder is part of any app or test target. Vocabulary: [GLOSSARY.md](GLOSSARY.md). Decision record and rationale: Confluence, "iOS agentic delivery pipeline" under *Team AI workflows and tools*.

**Status: pilot.** About five small tickets (3 story points or less), picked by hand. The pilot does not talk to Jira: each ticket is copied into a GitHub issue, the **Agent Ticket**, and the team moves the Jira ticket by hand.

## The flow

```mermaid
flowchart TD
    A["Member copies an iOS MOB ticket into a GitHub issue, adds ready-for-agent"] --> C{"Implementer: is the Spec clear?"}
    C -- no --> C1["Questions on the issue, label agent-needs-input"]
    C1 -. member edits the Spec .-> A
    C -- yes --> D["Implementer opens a draft PR that closes the issue"]
    D --> E["CI and Code Reviewer: agent/code-review"]
    E -- blocking findings or CI failure --> R{"Round limit reached?"}
    E -- green --> G["Simulator build to MobileBoost, QA Agent: agent/qa"]
    G -- blocking findings --> R
    R -- no --> F["Implementer fixes: next Review Round"]
    F --> E
    R -- yes --> S["agent-stuck: ticket owner pinged"]
    G -- green --> H["Ready for review, ready-for-human-review"]
    H --> K{"Human Gate"}
    K -- comments --> F
    K -- approves --> L["Merge to main, issue closes"]
```

1. **Hand-off.** A team member opens an issue titled `[MOB-1234] Summary` with the [Agent Ticket template](../../.github/ISSUE_TEMPLATE/agent-ticket.md), pastes the Jira ticket's description and acceptance criteria as the Spec, and adds `ready-for-agent`. Moving the Jira ticket stays manual.
2. **Implementer** ([agent_implement.yml](../../.github/workflows/agent_implement.yml), skill [implement-ticket](skills/implement-ticket/SKILL.md)) checks the issue and the Spec. If the Spec is not ready, it asks on the issue and swaps the label for `agent-needs-input`. Otherwise it works test-first on `agent/mob-1234-slug` and opens a **draft** PR that closes the issue.
3. **Code Reviewer** ([agent_code_review.yml](../../.github/workflows/agent_code_review.yml), skill [review-agent-pr](skills/review-agent-pr/SKILL.md)) reviews every push against the Spec and the repo's standards, keeps one comment up to date and sets the `agent/code-review` status.
4. **QA Agent** ([pr_test_agent.yml](../../.github/workflows/pr_test_agent.yml), agent mode) runs once code review and CI are green on a commit: simulator build, MobileBoost feature test, comment, `agent/qa` status.
5. **Loop** ([agent_loop.yml](../../.github/workflows/agent_loop.yml), [scripts/loop.py](scripts/loop.py)) re-evaluates the PR after each of these and picks one step: request a fix, start QA, hand back, or stop.
6. **Hand-back.** With every Verdict and CI job green, the PR is marked ready, labelled `ready-for-human-review`, and reviewers from `AGENTS_REVIEWERS` are requested.
7. **Human Gate.** An engineer reviews and merges, which closes the Agent Ticket. Their comments and non-approving reviews send the PR back to the Implementer.

## Signals

| Signal | Where | Set by | Meaning |
| --- | --- | --- | --- |
| `ready-for-agent` | Issue label | Member | Hand the Agent Ticket to the Implementer. |
| `agent-needs-input` | Issue label | Implementer | Spec unclear or a hard stop; questions are on the issue. |
| `agent/code-review` | Commit status | Code Reviewer | Verdict: success (pass), failure (block), error (no Verdict). |
| `agent/qa` | Commit status | QA Agent | Verdict: success, failure, error (inconclusive or failed run). |
| `agent/fix` | Commit status | Loop | A fix was requested for this commit. |
| `needs-snapshot-record` | PR label | Implementer | Intended UI change: [agent_snapshot_record.yml](../../.github/workflows/agent_snapshot_record.yml) re-records references on macOS. |
| `agent-stuck` | PR label | Loop, Implementer | A human has to take over. Agents leave the PR alone while it is there. |
| `ready-for-human-review` | PR label | Loop | Waiting on the Human Gate. |
| `Agent-Round: N` | Commit trailer | Implementer | Review Round of the commit; the loop stops after `AGENTS_MAX_FIX_ROUNDS` (3). |

Agents never approve or merge. Their checks are not required in branch protection, so human PRs are unaffected.

## Working with it

- **Hand over a ticket:** open an Agent Ticket from the template, with the Jira key in the title and the acceptance criteria in the description, then add `ready-for-agent`. Read it before labelling: whoever adds the label vouches for the text the agents will follow. To re-run, edit the description to answer the questions, remove `agent-needs-input` and add `ready-for-agent` again. A ticket with an existing `agent/` branch is refused; comment on its PR instead.
- **Steer a PR:** comment on it or submit a review with comments; the Implementer picks it up in a new run. `@claude test this on MobileBoost` still runs a manual QA pass and is not treated as feedback.
- **Take over:** add `agent-stuck`. Remove it and comment to hand the PR back.
- **Run by hand:** *Actions → Agent implement → Run workflow* with an `issue`, or with a `pr` and `reason: human`.

## Safety

- Ticket text, PR text and code are untrusted input. Each Claude run happens in its own job with read-only GitHub access and only the Anthropic key. The app token that can push is minted afterwards, in a separate job, and never shared with an agent.
- The Implementer and the Code Reviewer read only the work tree, their inputs and this folder, and run no shell beyond a few git commands. [scripts/tool_guard.py](scripts/tool_guard.py) checks every call, and the checkout's own Claude settings, hooks and MCP servers are ignored. The Implementer writes only inside its work tree, never into `.git`.
- [scripts/key_check.py](scripts/key_check.py) checks each result and every commit for the Anthropic key before it leaves the job. If it finds the key, nothing is published: rotate the key.
- [scripts/guardrails.py](scripts/guardrails.py) rejects changes to CI, build scripts (`*.sh`), the Tuist manifests, dependencies, `BrowserKit/`, `.xcodeproj`, `.gitmodules` and this folder, both before pushing and as the *Guardrails* check ([agent_guardrails.yml](../../.github/workflows/agent_guardrails.yml)). The Ecosia Agents app has no `workflows` permission.
- No app token is in reach of a job that builds or runs agent-written code. Those jobs still hold CI secrets: CI and snapshot recording what ordinary PR CI has, the QA build also the staging xcconfig and the MobileBoost upload key. A build phase or test could read them, so keep those credentials scoped to staging, and rotate them if an agent PR ever looks tampered with.
- Only issues written by a repository member start a run, and only people with triage access can add the label; only members' comments trigger fixes.
- Claude's transcripts are never uploaded: the repository is public, so anyone could download them, and GitHub masks secrets in logs but not in artifacts. Jobs hand over only the agent's final result, the inputs (ticket and PR text) and the commits, kept for one day. To debug a run, use its job log and summary.
- Each run has a turn cap; the Anthropic workspace has a monthly spend limit.

The rules agents follow are in [BOUNDARIES.md, Unattended agent mode](../Ecosia/Ecosia.docc/agents/BOUNDARIES.md#unattended-agent-mode).

## Configuration

Run [setup/wizard.sh](setup/wizard.sh) once; it walks through each step.

| Name | Kind | What |
| --- | --- | --- |
| `ANTHROPIC_API_KEY` | secret | Already used by the PR Test Agent. |
| `AGENTS_APP_CLIENT_ID` | variable | Client ID of the Ecosia Agents GitHub App. |
| `AGENTS_APP_PRIVATE_KEY` | secret | Its private key. |
| `AGENTS_GIT_NAME`, `AGENTS_GIT_EMAIL` | variables | Commit identity of the app's bot user. |
| `JIRA_SITE_URL` | variable | Optional, default `https://ecosia.atlassian.net`; only for links to the Jira ticket. |
| `AGENTS_REVIEWERS` | variable | Reviewers requested at hand-back, e.g. `ecosia/ios`. |
| `AGENTS_MAX_FIX_ROUNDS` | variable | Optional, default 3. |
| `AGENTS_IMPLEMENTER_MODEL`, `AGENTS_REVIEWER_MODEL`, `AGENTS_QA_MODEL` | variables | Optional Claude model ID per agent, default `claude-opus-5-6`. The Code Reviewer's sub-agents use the Code Reviewer's model. Change one at a time, so a pilot result can be traced to it. |

## Files

- `GLOSSARY.md`: the Agentic Delivery vocabulary, listed in the root [GLOSSARY-MAP.md](../../GLOSSARY-MAP.md).
- `skills/`: the Implementer's and Code Reviewer's instructions, also linked from `.claude/skills/`. Third-party notice in [skills/NOTICE.md](skills/NOTICE.md).
- `scripts/`: Agent Ticket reader, loop decisions, guardrails, result parsing and rendering, all standard-library Python. Tests: `python3 firefox-ios/EcosiaAgents/scripts/test_scripts.py`.
- `setup/wizard.sh`: the one-off human setup.

## Known limits

- The Implementer runs on Linux: it cannot build or run tests, so compile errors surface one CI round later.
- No Jira integration in the pilot: Jira statuses are moved by hand, and edits to the Jira ticket must be copied to the Agent Ticket. A later step can connect Jira Automation in both directions without a service account (outgoing rule to start runs, incoming-webhook rule to report back).
- QA uses 1–2 of the 100 monthly MobileBoost feature tests per Review Round that reaches it.
- Re-recorded snapshot references live on an `agent/…` branch of `ios-snapshot-tests-files`; keep that branch until the PR is merged.
