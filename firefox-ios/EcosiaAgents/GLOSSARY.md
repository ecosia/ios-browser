# Agentic Delivery

The process and vocabulary for handing iOS tickets to a chain of AI agents that carry them to a pull request on `main`, with a human as the final gate.

## Language

### Work

**Agent Ticket**:
A GitHub issue that mirrors one iOS MOB Jira ticket for the agents, titled with the ticket's key, which a team member hands over by adding the `ready-for-agent` label. The Jira ticket stays the team's record; the Agent Ticket is the agents' copy.
_Avoid_: Agent task, AI ticket, Jira ticket (for the issue)

**Label**:
A marker on an Agent Ticket or a pull request that signals a hand-off between humans and agents.
_Avoid_: Tag

**Spec**:
The Agent Ticket's description and acceptance criteria, treated as the source of truth for what to build and what to review against.
_Avoid_: Requirements doc, PRD

### Agents

**Implementer**:
The agent that turns an Agent Ticket into a pull request and resolves Findings on it.
_Avoid_: Coding agent, dev agent

**Code Reviewer**:
The agent that reviews an Implementer's pull request against the Spec and the repo's coding standards.
_Avoid_: Review bot, PR reviewer

**QA Agent**:
The MobileBoost agent that exercises the pull request's simulator build on a device and reports what it observed.
_Avoid_: PR agent, test agent, MobileBoost bot

### Review

**Finding**:
A single issue reported by the Code Reviewer, the QA Agent, CI, or a human on an agent pull request; either blocking or non-blocking.
_Avoid_: Comment, issue, remark

**Blocking Finding**:
A Finding that must be resolved before the pull request can reach the Human Gate.

**Non-blocking Finding**:
A Finding listed for the human reviewer's attention that does not hold the pull request back.
_Avoid_: Nit (too narrow)

**Review Round**:
One pass of code review, QA, and the Implementer's fixes on an agent pull request.
_Avoid_: Iteration, cycle

**Verdict**:
An agent's pass-or-block outcome for a Review Round, published as a status check rather than a GitHub approval.
_Avoid_: Approval

**Human Gate**:
The review by an Ecosia engineer that is the only approval allowing an agent pull request to merge to `main`.
_Avoid_: Final review, sign-off
