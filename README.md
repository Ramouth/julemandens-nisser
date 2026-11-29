# Julemandens nisser

A small Danish Christmas strategy game for children (about 11 and up). The star on the
tree at Nissehytten has gone dark and Julemanden has not come home. Alma, a young nisse,
gathers nisser, snowball throwers and julebukke, crosses the river and fights her way to
Julemandens værksted, where the grimlinger and their king hold him captive.

You explore a snowy map, recruit troops at dwellings, collect gold and ice crystals, and
fight turn-based battles on hex boards. All game text is in Danish.

The game runs in [Godot](https://godotengine.org/). Its rules are a C++ library
that is built on your machine the first time you start it.

## What you need

Played and tested by hand on Linux (Ubuntu 24.04, x86_64). **Windows and macOS are
checked by CI, not by hand:** on every push, GitHub builds the game on Windows and macOS
with the start scripts below and runs it headless in the official Godot build (see
`.github/workflows/build.yml`). Nobody has played it on those systems yet.

Every system needs:

| Dependency | Version | Notes |
|---|---|---|
| Godot | 4.7 or newer, the **standard** build (not .NET) | [godotengine.org/download](https://godotengine.org/download), or the 4.7.2 files on [github.com/godotengine/godot-builds/releases](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) |
| CMake | 3.22 or newer | |
| A C++17 compiler | GCC 11+, Clang 14+, Apple Clang (Xcode 14+) or MSVC (Visual Studio 2022) | |
| Git | any | or download the ZIP from GitHub |
| Internet access | on the first build only | the build downloads [godot-cpp](https://github.com/godotengine/godot-cpp) and [nlohmann/json](https://github.com/nlohmann/json) |

The Godot download for your system:

| System | Godot file | The program inside |
|---|---|---|
| Linux x86_64 | `Godot_v4.7.2-stable_linux.x86_64.zip` | `Godot_v4.7.2-stable_linux.x86_64` |
| Linux arm64 | `Godot_v4.7.2-stable_linux.arm64.zip` | `Godot_v4.7.2-stable_linux.arm64` |
| Windows | `Godot_v4.7.2-stable_win64.exe.zip` | `Godot_v4.7.2-stable_win64.exe` |
| macOS (Apple Silicon and Intel) | `Godot_v4.7.2-stable_macos.universal.zip` | `Godot.app` |

**Linux** (Ubuntu/Debian):

```bash
sudo apt install git cmake build-essential
```

**Windows:** install [Visual Studio Build Tools 2022](https://visualstudio.microsoft.com/downloads/#build-tools-for-visual-studio-2022)
and tick the workload **"Desktop development with C++"** (it brings the MSVC compiler and
CMake). From a terminal, the same with winget:

```powershell
winget install Microsoft.VisualStudio.2022.BuildTools --override "--wait --passive --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
winget install Git.Git
```

The full Visual Studio 2022 with the same workload works too. A separate CMake
(`winget install Kitware.CMake`) is used if it is on your `PATH`.

**macOS:** install Apple's command line tools, and CMake with [Homebrew](https://brew.sh):

```bash
xcode-select --install
brew install cmake
```

On macOS the library is built for both Apple Silicon and Intel, so the first build takes
about twice as long as on Linux.

Python 3 is only needed if you want to change the map or story (the generators in
`scripts/`). You do not need it to play.

## Download and play

```bash
git clone https://github.com/Ramouth/julemandens-nisser.git
cd julemandens-nisser
```

(Or use **Code → Download ZIP** on GitHub and unpack it.)

Then show the start script where Godot is. `GODOT_BIN` always wins; otherwise the
script looks in these places, in order:

- **Linux:** `.tools/godot/Godot_v4.7.2-stable_linux.x86_64` (or `..._linux.arm64`) in
  this folder, then `godot` or `godot4` on your `PATH`.
- **macOS:** `.tools/godot/Godot.app` in this folder, then `/Applications/Godot.app` and
  `~/Applications/Godot.app`, then `godot` on your `PATH`.
- **Windows:** a `Godot*.exe` in `.tools\godot\`, `.tools\` or this folder, then on your
  `PATH`, then in your Downloads folder, on the Desktop, in Program Files or in
  `%LOCALAPPDATA%\Programs`. Unzip the whole Godot zip; the start script uses
  `Godot_v4.7.2-stable_win64.exe`, not the `_console` one.

To name it yourself:

```bash
export GODOT_BIN=~/Downloads/Godot_v4.7.2-stable_linux.x86_64        # Linux
export GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot        # macOS
```

```powershell
$env:GODOT_BIN = "$HOME\Downloads\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe"   # Windows
```

Start the game:

- **Linux and macOS:** `scripts/run_godot.sh`
- **Windows:** double-click `run_godot.bat` in the folder, or run it from a terminal. It
  starts `scripts\run_godot.ps1` with PowerShell; nothing needs to be unblocked or
  installed for that. If something goes wrong, the window stays open with the message.

The first start takes a few minutes, because it downloads and compiles the C++ library.
Later starts are quick and only rebuild what changed. On Windows, close the game before
you start it again: Windows does not let the build replace the library while Godot
has it open.

What the script does:

1. It copies the shared art and data (`assets/`, `data/`) into `godot/content/`
   (`cmake -P scripts/stage_content.cmake`; only what changed is copied).
2. It builds the rules library into `godot/bin/` (`libumm_combat.so`, `.dll` or
   `.dylib`) in `godot/native/build/`.
3. It imports the assets and opens the game.

To open the project in the Godot editor instead, run `scripts/run_godot.sh --prepare`
(Windows: `run_godot.bat --prepare`), then open `godot/project.godot` in Godot.

## How to play

- **Map:**
  - Click a hex to see the route, and click again to walk there.
  - Visit dwellings to recruit troops ("Gå indenfor").
  - End the day when Alma has no moves left. Dwellings get new troops every week.
- **Gold:** Julemandens pengekiste at home and Gavelageret further east give gold once a
  week. Go back to collect it.
- **Things you find:**
  - Most gadgets only help when worn: open *Alma og ting* (**H**) and put them on.
  - Tryllestaven works as long as Alma carries it.
- **Battles:**
  - Your groups and the enemy's take turns in the order shown at the top.
  - Click a green hex to move, or a red enemy to attack. **D** defends.
  - With Tryllestaven, **S** (or the ★ Stjerneskud button) drops shooting stars on every
    enemy group. After that it must rest for 5 rounds.
  - *Lad spillet kæmpe* lets the game fight the battle for you.
- **Other keys:** **Q** quests (*Opgaver*), **G** show the hex grid.

## For developers

The rules live in C++ (`src/`), the presentation in Godot (`godot/scripts/`), and the
content in JSON (`data/`), generated from the scripts in `scripts/`.

- `scripts/verify.sh` runs the whole check:
  - the C++ tests
  - the Godot smoke tests
  - the generator drift check
  - a bot that plays the level in two styles

  Run `scripts/verify.sh quick` for the fast part, and `scripts/verify.sh captures` for
  screenshots, which go in `godot/artifacts/verify/`.
- The level is generated by `python3 scripts/gen_chapter_jul.py` (map) and
  `python3 scripts/chapter_jul_story.py` (story, fights, items).
- The plain C++ build (`CMakeLists.txt` at the root) also needs SDL2 and OpenGL headers.
  It is only used for the engine tests, not for playing.
- `scripts/verify.sh` and the root build are Linux-only. CI
  (`.github/workflows/build.yml`) runs `verify.sh quick` on Linux, and on Windows and
  macOS builds with `run_godot.bat --prepare` / `scripts/run_godot.sh --prepare`, runs
  the native tests (`ctest -C Debug`) and two headless smokes. The built libraries are
  kept as the run's artifacts.

This game is built on the engine of an earlier project, *Raids of Umm'Natur*.
