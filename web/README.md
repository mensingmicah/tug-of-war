# Browser build

`tools/export_web.sh` builds the game for a browser into `build/web/` (about 50 MB, gitignored). It exports from a temporary copy of the project with smaller, compressed textures (`tools/web_copy.py`), because the host takes no file over 32 MB; the PC game keeps the full ones. It downloads Godot and the web export template if they are missing. It needs Python 3.

- `shell.html` is the start page: controls, loading progress, Play buttons, and the code that puts the split engine back together.
- `cover.jpg` is its background, a screenshot of the browser build.
- Browser-only rendering lives in `art_kit/scripts/browser_look.gd`, plus the `.web` overrides in `project.godot`. The PC look does not use either.

## Refreshing Micah's private link

The build is hosted as a claude.ai artifact that only Micah can open. A Claude session refreshes it at the same link:

1. On an up-to-date `main`, run `tools/export_web.sh`.
2. Publish every file in `build/web/` to the existing artifact with `publish_files`, `mode: "replace"`. The artifact's id is in the project's memory.

To try a build locally, run `python3 -m http.server -d build/web` and open `http://localhost:8000`.
