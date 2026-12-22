#!/usr/bin/env bash
# Project check: imports the project and runs every GUT test headless. Exit 0 = pass.
# tools/godot_bin.sh finds or downloads Godot.
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/godot_bin.sh

# Import first so a fresh clone has its class cache and imported resources.
"$godot_bin" --headless --path . --import >/dev/null 2>&1 || true

# GUT exits non-zero when any test fails or errors.
"$godot_bin" --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
