---
name: work-issue
description: Carry out one GitHub issue in this repo from start to pull request. Use when asked to "work issue #N" or given an issue number to build.
argument-hint: "[issue-number]"
---

# Work issue #$ARGUMENTS

Carry out issue #$ARGUMENTS in this repo. The issue description holds the instructions. `AGENTS.md` holds the definition of done.

## 1. Check the branch first

Run `git branch --show-current` and `git status -sb`. Expected: the default branch, clean, not behind.

- Behind: run `git pull --ff-only`, then re-read `AGENTS.md`.
- Dirty: stop and report what is uncommitted. Do nothing else.

Then create a work branch named `issue-$ARGUMENTS-short-slug`.

## 2. Read the hand-off

- Read the issue with its comments (`gh issue view $ARGUMENTS --comments`; in a cloud session, `gh api repos/mensingmicah/tug-of-war/issues/$ARGUMENTS` and its `/comments`). The description is the plan. Comments are earlier progress: resume from the last one.
- Read the **Current phase:** line at the top of `AGENTS.md`, then that phase's review rule in `docs/roadmap.md`.
- Stop and say what is missing if the issue has no `agent:` label, has no "Done when", or its `Suggested:` line names a stronger model than the one you are running on. Do not guess at a plan.

## 3. Do the work

- Stay inside the issue. An idea outside it goes under **Ideas to park?** in the report, and is not built.
- **Park and continue.** When a step needs a ruling, back that step out, add it to one list headed **Waiting on the owner**, and keep going on everything that doesn't depend on it.
- Post progress as comments on the issue: one short comment at each stage (started, each milestone, blocked, pull request opened). A fresh session must be able to resume from the comments alone. Never put progress in the description.

## 4. Finish

Follow the definition of done in `AGENTS.md`, every numbered item. Open the pull request with the repo's template and `Closes #$ARGUMENTS`. Merge it yourself (squash) when the definition of done in `AGENTS.md` allows.

## 5. Report

Report what changed, the checks you ran with their results, **Ideas to park?**, and **Waiting on the owner**. End the report with **In plain terms:** covering what changed, what's next, and what's needed from the owner.

---

## Skill record

- **Goal and success test:** one issue goes from its description to an open pull request without the owner restating the standard frame. It worked if the session checked the branch before anything else, the issue has progress comments, the pull request uses the template and contains `Closes #N`, and the report ends with "In plain terms:".
- **Model assumption:** written for current Claude models in Claude Code at the effort named on the issue's `Suggested:` line. The explicit step list is a workaround: sessions skip the branch check and progress comments when the frame isn't spelled out. Delete any step a newer model does unprompted.
- **Review date:** 2027-02-11, or the next major model release, whichever comes first.
