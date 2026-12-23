#!/usr/bin/env bash
# Builds the browser version into build/web/. Publish that whole folder: see web/README.md.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/godot_bin.sh

# export_presets.cfg names this path, so a version bump has to change both.
template=".tools/web_nothreads_release_${GODOT_VERSION}.zip"
if [[ ! -f "$template" ]]; then
  echo "Downloading the web export template..."
  python3 tools/fetch_web_template.py "${GODOT_RELEASE_URL}/Godot_v${GODOT_VERSION}_export_templates.tpz" "$template"
fi

out=build/web
rm -rf "$out"
mkdir -p "$out"
# Exported from a copy whose textures are smaller and lossy: the PC's would make a download of over
# 100 MB. The copy is kept, so only changed files are imported again.
root="$PWD"
copy="${TMPDIR:-/tmp}/tug-of-war-web"
python3 tools/web_copy.py "$root" "$copy"
"$godot_bin" --headless --path "$copy" --import >/dev/null 2>&1 || true
"$godot_bin" --headless --path "$copy" --export-release Web "$root/$out/index.html" >build/export.log 2>&1 \
  || { tail -20 build/export.log; exit 1; }
[[ -s "$out/index.wasm" && -s "$out/index.pck" ]] || { echo "Export failed, see build/export.log" >&2; exit 1; }

cp web/cover.jpg art_kit/fonts/BarlowCondensed-SemiBold.ttf "$out/"
build="$(date +%Y-%m-%d), $(git rev-parse --short HEAD)$(git diff --quiet HEAD || echo ' plus local changes')"
# The host takes files up to 32 MiB and no .pck files, so split the engine and store the game data
# as text. web/shell.html puts both back together.
python3 - "$out" "$build" <<'PY'
import base64, pathlib, sys
out, build = pathlib.Path(sys.argv[1]), sys.argv[2]
PART = 20_000_000
engine = (out / "index.wasm").read_bytes()
parts = [engine[i:i + PART] for i in range(0, len(engine), PART)]
for n, part in enumerate(parts, 1):
    (out / f"engine-{n}.wasm").write_bytes(part)
data = base64.b64encode((out / "index.pck").read_bytes()).decode()
(out / "game-data.js").write_text(f'const GAME_DATA = "{data}";\n')
page = out / "index.html"
html = page.read_text(encoding="utf-8")
for key, value in {"__BUILD__": build, "__ENGINE_PARTS__": len(parts), "__ENGINE_BYTES__": len(engine)}.items():
    html = html.replace(key, str(value))
page.write_text(html, encoding="utf-8")
PY
rm "$out/index.wasm" "$out/index.pck"
rm -f "$out/index.png"
too_big="$(find "$out" -size +32M)"
[[ -z "$too_big" ]] || { echo "Over the host's 32 MiB limit: $too_big" >&2; exit 1; }
ls -la "$out"
