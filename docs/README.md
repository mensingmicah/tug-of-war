# Docs map

Where each kind of document lives, and who may edit it.

| Path | What goes there | Who edits |
|---|---|---|
| `AGENTS.md` | The **Current phase:** line, agent instructions, the definition of done, Lessons | Setup sessions; design sessions change the phase line; any session adds a lesson |
| `CONTEXT.md` | Terms with a project-specific meaning | Anyone, when a term is resolved |
| `docs/design.md` | What the game is now, in short; no tuning numbers | Any session, in the pull request that adds, cuts or changes a feature |
| `docs/roadmap.md` | Phases, review rules and exit criteria | Design sessions |
| `docs/decisions.md` | What the project does and why: decisions D-001 onward | Design sessions only |
| `docs/open-questions.md` | Open questions and parked ideas with no schedule | Design sessions |
| `docs/adr/NNNN-slug.md` | How it is built: hard-to-reverse technical choices (create the folder when the first one is needed) | Build sessions |
| `docs/handoff.md` | How work passes between sessions | Setup sessions |
| `docs/agents/` | Issue tracker, labels, and domain-doc rules | Setup sessions |
| `helper/`, `.claude/` | The read-only helper and the `work-issue` skill | Setup sessions |

A **design session** decides things with Micah (usually a Claude Project chat). A **build session** carries out an issue (Claude Code or Antigravity). A **setup session** changes how the repo itself is organised.

## Rules

- **What it does vs. how it is built.** A choice about behaviour, scope or user experience goes in `docs/decisions.md`. A choice about language, hosting, data format or architecture goes in an ADR, and only when it is hard to reverse.
- **Build sessions never edit the decision log.** A build session that finds a decision must change files an `agent:claude-chat` issue: what it found, which D-entry it touches, and the proposed change. Micah decides it in a design session.
- **Issue vs. open question.** An item becomes an issue only when it is actionable and has a clear "done". Unscheduled thinking stays in `docs/open-questions.md`. Each item lives in exactly one place: when one is promoted to an issue, delete its line from the file.
- **No status file.** Status is the **Current phase:** line in `AGENTS.md` plus the open issues.
