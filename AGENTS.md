# tug-of-war: agent instructions

A single-player 3D hero-commander game: fight on foot, capture pads, build on them, and lead pushes toward the enemy base.

**Current phase:** 2. Prototype

**Owner's working rules:** `mensingmicah/agent-context` (private), starting at its `AGENTS.md`. Follow them if your session can read that repo. If it can't, this file and `docs/` are enough: say so once in your report and carry on.

**Cloud sessions:** if `mensingmicah/agent-context` isn't available in this session, attach it read-only where your tool allows (Claude Code: `add_repo` with read access, then shallow-clone it; Antigravity: it must be attached to the project as a connected repository), then read its `AGENTS.md` and `rules/working-with-micah.md` before starting work. If you can't reach it, say so in your first reply and ask the owner to attach it, rather than working from memory.

## Read before you act

- **Status:** the **Current phase:** line above, plus open issues. There is no status file. `docs/roadmap.md` defines each phase, its review rule and its exit criteria.
- **Picking up or handing off work:** `docs/handoff.md`. The issue description is the hand-off.
- **Creating or moving a document:** `docs/README.md` says where each kind goes and who edits it.
- **Naming a project concept:** `CONTEXT.md`. Use its terms.
- **Issues and labels:** `docs/agents/issue-tracker.md`.

## Definition of done

A session that changes files is done when:

1. The work is on a branch, in a pull request that uses `.github/pull_request_template.md` and contains `Closes #N`. Merge it yourself (squash) once the project's checks pass, it has no merge conflict, and the current phase's review rule is met. Micah doesn't review pull requests (his call, 2026-12-18); a pull request that changes a D-entry or needs his decision waits for him instead.
2. The project's checks pass: `tools/check.sh` (Godot headless import, then every GUT test in `tests/`).
3. Review matches the current phase's review rule in `docs/roadmap.md`.
4. Decisions the work turned out to need are filed as issues, not made. Build sessions never edit `docs/decisions.md`.
5. The docs match the change, in the same pull request:
   - **`docs/design.md`**: update it when a feature is added, cut or works differently. It says what the game is now, briefly, without tuning numbers.
   - **`CONTEXT.md`**: update it when a term is added, renamed or changes meaning.
   - **Issues**: close what's finished, correct descriptions that are out of date, and put Micah's playtest reactions on #16 in his words.
   - **Skip** write-ups of experiments that may be dropped. A real choice made or reversed goes through item 4.
6. Ideas outside the task are listed under **Ideas to park?** in the report, one line each.
7. Durable lessons are added below.
8. The report ends with **In plain terms:** what changed, what's next, and what's needed from Micah.

## Lessons

Durable facts a session learned about this project: a command, a quirk, a convention. One or two lines each, with the date. `CLAUDE.md` only imports this file, so project lessons go here.

**Cap: 10.** To add an eleventh, first remove one: delete a lesson that a test, script or doc now enforces, merge two that overlap, or move one that concerns a single folder into that folder's README. At every phase change, re-read the list and delete what no longer applies.

- 2026-12-18: Run Godot headless with `tools/check.sh`. It uses `$GODOT`, else `godot` on PATH, else downloads 4.6.3 to `.tools/` (Linux x86_64 only). On Windows, point `GODOT` at the `_console.exe` build and run it from Git Bash. Keep GUT on 9.6.x while pinned to 4.6.
- 2026-12-18: Every gameplay number goes in `data/tuning.json`, read with `Tuning.get_value("section.key")` (autoload `scripts/tuning.gd`). Commit the `.uid` files Godot creates next to scripts.
- 2026-12-18: Headless Godot's root viewport is 64x64, so camera or frustum tests put the camera in a 1920x1080 `SubViewport`. For a real screenshot in a cloud session, `sudo apt-get install -y mesa-vulkan-drivers` (lavapipe) and run under `xvfb-run` with the default Forward+ renderer, so shots match what players see (opengl3 drops SSAO, volumetric fog and SSR); save `get_viewport().get_texture().get_image()` after `await RenderingServer.frame_post_draw` (2026-12-19). Drive it from a throwaway scene under gitignored `.tools/` (`godot --path . res://.tools/x.tscn`), not `-s` script: a `-s` SceneTree script can't see autoloads like `Tuning` (2026-12-18).
- 2026-12-18: Tests step units and shots by hand (`Unit.tick`, `Projectile.step`) with physics processing off. `UnitSpacing` caches its neighbor grid per physics frame, so call `UnitSpacing.invalidate()` between manual steps or separation reads stale cells.
- 2026-12-18: To time matches, run an AI-vs-AI throwaway scene under `.tools/` (two `EnemyCommander`s, one per side, plus `MatchFlow` with `pause_on_end = false`) with `godot --headless --fixed-fps 60 --path . res://.tools/x.tscn`: a 3-minute match takes about 10 s. Give each side a `Proctor` and its `reinforcements` (`PlayerReinforcements` under main) too, or it claims by timer or never buys an army. Results now vary a lot by seed (routes and aim are random), so compare several (2026-12-22).
- 2026-12-18: Visuals live in `res://art_kit/` scenes, instanced by gameplay scripts as a child named `Visual` (hit flashes find it by that name). Change looks there, not in gameplay scripts. Rendered match screenshots take about 2 s of wall time per simulated second under `xvfb-run`, so pick a few timestamps.
- 2026-12-22: `tools/export_web.sh` builds the browser version; `web/README.md` says how to publish it. Browsers use the Compatibility renderer: check a new visual there with `--rendering-method gl_compatibility --rendering-driver opengl3` (no decals, volumetric fog, SSAO, SSIL or SSR).
- 2026-12-22: Sounds come from `tools/make_sounds.py` (numpy) and play with `Sfx.play("name", position)`. Match-level sound, shake and alerts belong in `scripts/match/match_feel.gd`, which only listens to signals.
