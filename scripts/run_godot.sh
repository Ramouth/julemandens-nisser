#!/usr/bin/env bash
# Linux and macOS launcher (Windows: run_godot.bat). Builds the native library,
# stages the shared assets without changing the C++ game's originals, imports, runs.
#   scripts/run_godot.sh [--prepare] [godot arguments...]
# GODOT_BIN wins; otherwise .tools/godot, /Applications/Godot.app, then godot on PATH.
set -euo pipefail
project_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot_project="$project_root/godot"
cmake -P "$project_root/scripts/stage_content.cmake"
"$project_root/scripts/build_godot_combat.sh"

if [[ "${1:-}" == "--prepare" ]]; then
    echo "Shared assets staged. Open godot/project.godot in Godot 4.7 or newer."
    exit 0
fi

godot_bin="${GODOT_BIN:-}"
if [[ -z "$godot_bin" ]]; then
    for candidate in "$project_root/.tools/godot/Godot_v4.7.2-stable_linux.x86_64" \
                     "$project_root/.tools/godot/Godot_v4.7.2-stable_linux.arm64" \
                     "$project_root/.tools/godot/Godot.app/Contents/MacOS/Godot" \
                     "/Applications/Godot.app/Contents/MacOS/Godot" \
                     "$HOME/Applications/Godot.app/Contents/MacOS/Godot" \
                     godot godot4; do
        if command -v "$candidate" >/dev/null 2>&1; then
            godot_bin="$candidate"
            break
        fi
    done
fi
if [[ -z "$godot_bin" ]]; then
    echo "Godot is missing. Install Godot 4.7+, or set GODOT_BIN to its executable." >&2
    exit 1
fi

# Import before launch so a fresh checkout also works from the command line.
"$godot_bin" --headless --path "$godot_project" --editor --import --quiet
exec "$godot_bin" --path "$godot_project" "$@"
