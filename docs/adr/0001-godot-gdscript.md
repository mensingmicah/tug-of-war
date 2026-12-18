# Godot 4.6 with GDScript

Status: accepted (Micah, 2026-12-18); version pin revised the same day (D-033)

The game is built in Godot using GDScript, pinned to the mature 4.6 series (latest 4.6.x maintenance release; 4.6.3 shipped 2026-05-20), not the newest release, targeting Windows PC first with keyboard and gamepad. The project is built almost entirely by AI agents, so the deciding factor was that agents can read and change everything as plain text (scenes and scripts are text files) and run game logic headless for automated tests. Godot also gives Micah an editor to see and tweak levels, is free and open source, and covers the design's 3D needs (fog, glow, about 80 units on screen, a flat gameplay plane under a fixed camera). GDScript over C# because Godot's web export supports GDScript projects, which keeps browser builds possible for sharing.

## Version pin

Godot 4.8 (released 2026-12-10) was the first pick. An outside review pointed out that agents have no training data on a days-old release and would write outdated or invented API calls. 4.6 has been out since January 2026 with maintenance releases, so agents know it well. Move to a newer release only when a needed feature exists only there, and then add that release's API changes to the repo docs for agents.

## Considered options

- **Three.js + TypeScript (web):** best agent knowledge and instant browser sharing, but no editor, physics or scene system; runner-up.
- **Unity 6:** mature 3D and C#, but scenes and prefabs are machine-generated files agents edit poorly, pushing work into editor clicks.
- **Unreal 5:** closest to the reference look, but binary assets and Blueprints that agents can't read; slow, heavy builds.
- **Bevy 0.20 (Rust):** all code, but no stable editor and breaking changes every release.

## Consequences

- Godot's 3D is less polished than Unity or Unreal; the art direction (D-023) is already simplified to suit it.
- Exact pin: **Godot 4.6.3-stable** (set in issue #7). Tests use **GUT 9.6.1**, vendored in `addons/gut/`; GUT 9.7.x needs Godot 4.7 and fails to parse on 4.6. `tools/check.sh` runs the tests headless and is the check command in `AGENTS.md`.
