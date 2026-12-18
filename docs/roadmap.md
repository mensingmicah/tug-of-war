# Roadmap

The **Current phase:** line lives at the top of `AGENTS.md`, so every session loads it. It names one of the phases below. A design session updates it when a phase's exit criteria are met. Each phase has a GitHub milestone of the same name, and issues for that phase attach to it.

Replace the phases below with this project's own. Keep three things for every phase: what it is, a **Review rule**, and an **Exit** list that can be checked.

## 1. Design

Decide what the project does, recorded as D-entries in `docs/decisions.md`.

**Review rule:** none. Micah decides each entry in the session.

**Exit:**
- `docs/design.md` is approved and merged.
- Platform needs are listed and an engine and platform are chosen, recorded as an ADR in `docs/adr/`. Done: ADR 0001, Godot 4.8 with GDScript.
- An outside review of `docs/design.md` (Micah is having Gemini look at it) is done, and any changes are made in a design session.
- The minimum playable version's issues are filed under the **2. Prototype** milestone.

## 2. Prototype

Throwaway code that answers whether the design works.

**Review rule:** no review per pull request. At each milestone, one review checks the code against the decision log.

**Exit:**
- The minimum playable version in `docs/design.md` runs on Micah's PC.
- Micah has played at least ten matches and a D-entry records the answers: is holding versus sending a real choice, and does leading a push feel good?
- Auto-aim versus manual aim is decided (D-008, D-013).

**Check-in:** if this phase runs past 8 weeks, a design session decides whether to continue or move on. This is a decision point, not a deadline.

## 3. Final build

**Review rule:** every pull request gets an agent code review, run in a fresh session and not by the session that wrote the code, with the results pasted into the pull request before merge.

**Exit:**
- TODO: set at the end of phase 2.
