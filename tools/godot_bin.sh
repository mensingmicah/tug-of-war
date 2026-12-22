# Sourced by the other tools, from the repo root. Sets godot_bin to the first of: $GODOT,
# `godot` on PATH, or (Linux x86_64 only) a pinned download cached in .tools/ (gitignored).
GODOT_VERSION="4.6.3-stable"
GODOT_RELEASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}"

if [[ -n "${GODOT:-}" ]]; then
  godot_bin="$GODOT"
elif command -v godot >/dev/null 2>&1; then
  godot_bin="$(command -v godot)"
elif [[ "$(uname -s)-$(uname -m)" == "Linux-x86_64" ]]; then
  godot_bin=".tools/Godot_v${GODOT_VERSION}_linux.x86_64"
  if [[ ! -x "$godot_bin" ]]; then
    echo "Downloading Godot ${GODOT_VERSION}..."
    mkdir -p .tools
    curl -sSLf -o .tools/godot.zip "${GODOT_RELEASE_URL}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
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
