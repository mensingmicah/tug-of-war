#!/usr/bin/env bash
# Project check: imports the project and runs every GUT test headless. Exit 0 = pass.
# Godot binary, in order: $GODOT, then `godot` on PATH, then (Linux x86_64 only) a
# pinned 4.6.3 download cached in .tools/ (gitignored).
set -euo pipefail

GODOT_VERSION="4.6.3-stable"
cd "$(dirname "$0")/.."

if [[ -n "${GODOT:-}" ]]; then
  godot_bin="$GODOT"
elif command -v godot >/dev/null 2>&1; then
  godot_bin="$(command -v godot)"
elif [[ "$(uname -s)-$(uname -m)" == "Linux-x86_64" ]]; then
  godot_bin=".tools/Godot_v${GODOT_VERSION}_linux.x86_64"
  if [[ ! -x "$godot_bin" ]]; then
    echo "Downloading Godot ${GODOT_VERSION}..."
    mkdir -p .tools
    curl -sSLf -o .tools/godot.zip \
      "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
    unzip -o -q .tools/godot.zip -d .tools
    rm .tools/godot.zip
  fi
else
  echo "No Godot found. Set GODOT to your Godot ${GODOT_VERSION} binary (console build on Windows)." >&2
  exit 2
fi

version="$("$godot_bin" --headless --version)"
if [[ "$version" != 4.6.* ]]; then
  echo "Expected Godot 4.6.x (ADR 0001), got $version" >&2
  exit 2
fi
echo "Godot $version"

# Import first so a fresh clone has its class cache and imported resources.
"$godot_bin" --headless --path . --import >/dev/null 2>&1 || true

# GUT exits non-zero when any test fails or errors.
"$godot_bin" --headless --path . -s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json
