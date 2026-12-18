# Handoff between sessions

How work passes between design sessions, build sessions, and the helper. The repo and its GitHub issues are the only channel. Chat history is not a record.

## Session start

- **Design session:** read the **Current phase:** line in `AGENTS.md`, triage open `needs-triage` issues (`docs/agents/issue-tracker.md`), then review open `agent:claude-chat` issues.
- **Build session:** check the branch, then read the issue it was pointed to, `AGENTS.md`, and the Current phase line. In Claude Code, `/work-issue N` does this.

## Design to build: the issue is the hand-off

1. The design session writes the issue: full instructions in the description, the `Suggested:` line, the right `agent:` label, and the phase milestone (rules in `docs/agents/issue-tracker.md`).
2. It gives Micah a short pointer prompt. The label goes on one bold line above the code block, taken from the issue's `Suggested:` line. The block holds only the text to paste.
3. The build session posts progress as issue comments and opens a pull request containing `Closes #N`.

**Run in:** Claude Code, the project folder · **Model:** from the issue · **Effort:** from the issue

```
/work-issue N
```

**Run in:** Claude Code cloud session, or any session where the skill isn't available · **Model:** from the issue · **Effort:** from the issue

```
Work issue #N in mensingmicah/tug-of-war. First, in the mensingmicah/tug-of-war checkout, run `git branch --show-current` and `git status -sb`. Read that repo's AGENTS.md and follow it. If the rules repo it names is attached to this session, read that repo's AGENTS.md too. Then follow .claude/skills/work-issue/SKILL.md from mensingmicah/tug-of-war, with N as the issue number.
```

**Run in:** Antigravity, the project folder · **Model:** from the issue

```
Work issue #N in mensingmicah/tug-of-war. First run `git branch --show-current` and `git status -sb`, and stop if the tree is dirty. Read AGENTS.md and follow it. The issue description holds every step. Post progress as comments on the issue. Open a pull request containing "Closes #N" and merge it only when AGENTS.md's definition of done allows. End your report with "In plain terms:" covering what changed, what's next, and what's needed from Micah.
```

## Build to design

- **A decision that needs to change:** an `agent:claude-chat` issue (`docs/README.md`).
- **Ideas to park and results:** the final report and the pull request description.
- The next design session picks these up in its session-start review.

## Changes asked of the helper

The helper (`helper/`) never changes anything. It names the agent to give the change to and drafts the labeled prompt.

| The change | Give it to |
|---|---|
| A decision, a roadmap or phase change, a new or rewritten issue | A design session |
| Code or content described by an issue with an `agent:` label | A build session: Claude Code, or Antigravity for `agent:antigravity` issues |
| How the repo is organised (docs map, labels, skills) | A setup session in Claude Code |

## Antigravity

- It runs locally, so it needs a local clone of this repo. It reads `AGENTS.md` from the workspace root.
- It takes only `agent:antigravity` issues, which are self-contained: every step written out, no Claude skills or slash commands.
- It cannot review its own work with a Claude skill. Where the phase's review rule calls for a review, a Claude Code session reviews its pull request before merge.

## Reaching the owner's working rules

`AGENTS.md` names one rules repo. How a session gets to read it depends on where the session runs:

| Session | How it reaches the rules repo |
|---|---|
| Claude Code on the owner's machine | A user-level SessionStart hook pulls a local clone and loads its rules (or `~/.claude/CLAUDE.md` imports them). Nothing is needed in this repo. |
| Claude Code cloud session | User-level files don't travel to the cloud. The rules repo has to be attached to the session as a second repository. |
| Claude Project | The Project instructions have each chat attach the rules repo (and this repo) live, read-only, at the start. Don't use project knowledge copies: they go stale until synced. |
| Antigravity | A local clone of the rules repo, and a user-level `~/.gemini/GEMINI.md` that points to it. |

A session that can't reach the rules repo still works from this repo alone.
