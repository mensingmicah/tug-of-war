# Godot 4.8 with GDScript

Status: accepted (Micah, 2026-12-18)

The game is built in Godot 4.8 (released 2026-12-10) using GDScript, targeting Windows PC first with keyboard and gamepad. The project is built almost entirely by AI agents, so the deciding factor was that agents can read and change everything as plain text (scenes and scripts are text files) and run game logic headless for automated tests. Godot also gives Micah an editor to see and tweak levels, is free and open source, and covers the design's 3D needs (fog, glow, about 80 units on screen). GDScript over C# because Godot's web export supports GDScript projects, which keeps browser builds possible for sharing.

## Considered options

- **Three.js + TypeScript (web):** best agent knowledge and instant browser sharing, but no editor, physics or scene system; runner-up.
- **Unity 6:** mature 3D and C#, but scenes and prefabs are machine-generated files agents edit poorly, pushing work into editor clicks.
- **Unreal 5:** closest to the reference look, but binary assets and Blueprints that agents can't read; slow, heavy builds.
- **Bevy 0.20 (Rust):** all code, but no stable editor and breaking changes every release.

## Consequences

- Godot's 3D is less polished than Unity or Unreal; the art direction (D-023) is already simplified to suit it.
- The check command should run Godot headless tests (for example GUT or gdUnit4); set it in `AGENTS.md` once the first test exists.
