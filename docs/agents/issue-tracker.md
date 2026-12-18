# Issue tracker: GitHub

Issues for this project live on `mensingmicah/tug-of-war`.

## Tooling

- **A local machine:** the full `gh` CLI works.
- **Cloud sessions and Claude Project chats:** use `gh api` REST endpoints (for example `gh api repos/mensingmicah/tug-of-war/issues -f title=... -f body=...`). GraphQL-backed commands such as `gh pr create` and `gh issue create` may be blocked there. If `gh api` is unavailable, use the GitHub MCP tools.

## Labels and readiness

Labels are listed in `docs/agents/triage-labels.md`.

- An `agent:` label names who picks the issue up **and** means it is ready. Add it only once the issue is fully specified.
- Unready issues carry `needs-triage` (not yet evaluated) or `needs-info` (waiting on an answer) and no `agent:` label.
- **The description holds the instructions; comments hold progress.** Edit the description when the plan changes.
- **Every buildable issue** includes this line:

  `Suggested: <model> · <effort> · Antigravity-eligible: yes/no`

  It decides the label (`Antigravity-eligible: yes` gets `agent:antigravity`, otherwise `agent:claude-code`) and the label on the pointer prompt (`docs/handoff.md`).
- **`agent:antigravity` issues are fully self-contained:** every step written out, no Claude skills or slash commands, all needed context in the description or in linked repo files.
- Each issue attaches to the milestone of the phase it belongs to (`docs/roadmap.md`).

## A buildable issue's description

1. **Problem:** what is wrong or missing, in two or three sentences.
2. **Plan:** the steps, the files or area, and what must not change.
3. **Done when:** a test that can be checked.
4. The `Suggested:` line.

## Idea capture and triage

- **Inbox.** Every new idea starts as an issue with `needs-triage` and nothing else: a short title, the idea in the author's own words, one line of context, and any related D-entries.
- **Triage** happens at the start of each design session, over all open `needs-triage` issues:
  - *Speculative:* add a line under **Parked ideas** in `docs/open-questions.md`, then close the issue as not planned with a comment linking that line.
  - *Actionable:* keep it open, write the full instructions into the description, and swap `needs-triage` for the right `agent:` label, or `needs-info`.

## When a skill says "publish to the issue tracker" or "fetch the ticket"

Create a GitHub issue, or read the issue with its comments.
