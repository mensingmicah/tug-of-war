# Domain docs

How agents and engineering skills use this repo's domain documentation. Layout: single-context. The full docs map is `docs/README.md`.

## Before exploring, read these

- **`CONTEXT.md`** at the repo root: project-specific terms.
- **`docs/decisions.md`**: what the project does and why. Read the D-entries that touch the area you're working in.
- **`docs/adr/`**: hard-to-reverse technical choices, once any exist.

If a file doesn't exist yet, proceed without it.

## Where decisions are recorded

A decision about what the project does goes in `docs/decisions.md`, and only a design session writes it there. A build session that finds a decision must change files an `agent:claude-chat` issue. `docs/adr/` is only for hard-to-reverse technical choices.

## Use the project's vocabulary

When your output names a domain concept (an issue title, a proposal, a test name), use the term as defined in `CONTEXT.md`. If the concept isn't there, either you're inventing language the project doesn't use, or there's a real gap: say which.

## Flag conflicts

If your output contradicts a D-entry or an ADR, say so explicitly. Do not silently override it:

> _Contradicts D-012, but worth reopening because…_
