# Windows launcher (Linux and macOS: scripts/run_godot.sh). Builds the native library,
# stages the shared assets without changing the C++ game's originals, imports, runs.
#   powershell -ExecutionPolicy Bypass -File scripts\run_godot.ps1 [--prepare] [godot arguments...]
# or double-click run_godot.bat. GODOT_BIN wins; otherwise Godot*.exe in .tools\godot,
# .tools or the repository folder, on PATH, then in Downloads, Desktop and Program Files.
# CMake comes from PATH or from Visual Studio's own copy; it builds with the newest
# Visual Studio it finds (set CMAKE_GENERATOR, e.g. "MinGW Makefiles", for another).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$project = Join-Path $root 'godot'
$native = Join-Path $project 'native'
$build = Join-Path $native 'build'

function Find-CMake {
    $onPath = Get-Command cmake -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($onPath) { return $onPath.Source }
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    if (Test-Path $vswhere) {
        foreach ($vs in & $vswhere -all -products * -property installationPath) {
            $bundled = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe'
            if (Test-Path $bundled) { return $bundled }
        }
    }
    $installed = Join-Path $env:ProgramFiles 'CMake\bin\cmake.exe'
    if (Test-Path $installed) { return $installed }
    return $null
}

function Invoke-Native([string]$exe, [string[]]$arguments) {
    & $exe @arguments
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path -Leaf $exe) failed (exit $LASTEXITCODE)" }
}

# The game's executable, not the _console one (that is for scripts and CI).
function Find-Godot {
    if ($env:GODOT_BIN) { return $env:GODOT_BIN }
    foreach ($folder in @((Join-Path $root '.tools\godot'), (Join-Path $root '.tools'), $root)) {
        $found = Get-ChildItem -Path $folder -Filter 'Godot*.exe' -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '*_console.exe' } | Sort-Object Name -Descending | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    foreach ($name in @('godot', 'godot4', 'Godot*.exe')) {
        $onPath = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '*_console.exe' } | Select-Object -First 1
        if ($onPath) { return $onPath.Source }
    }
    $places = @((Join-Path $env:USERPROFILE 'Downloads'), (Join-Path $env:USERPROFILE 'Desktop'),
                $env:ProgramFiles, (Join-Path $env:LOCALAPPDATA 'Programs'))
    foreach ($folder in $places) {
        if (-not $folder -or -not (Test-Path $folder)) { continue }
        $found = Get-ChildItem -Path $folder -Filter 'Godot_v4*.exe' -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '*_console.exe' } | Sort-Object Name -Descending | Select-Object -First 1
        if ($found) { return $found.FullName }
    }
    return $null
}

# Godot.exe is a window program: PowerShell would not wait for it without Start-Process -Wait.
function Invoke-Godot([string]$godot, [string[]]$arguments) {
    $line = ($arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
    $process = Start-Process -FilePath $godot -ArgumentList $line -Wait -NoNewWindow -PassThru
    return $process.ExitCode
}

$cmake = Find-CMake
if (-not $cmake) {
    Write-Error ("CMake is missing. Install Visual Studio Build Tools 2022 with 'Desktop development with C++' " +
                 "(it brings CMake), or CMake from https://cmake.org (winget install Kitware.CMake).")
}

Invoke-Native $cmake @('-P', (Join-Path $root 'scripts\stage_content.cmake'))

# Configure once, and again when CMakeLists.txt or the build profile changes (as build_godot_combat.sh).
$stamp = Join-Path $build '.configured'
$stale = -not (Test-Path (Join-Path $build 'CMakeCache.txt')) -or -not (Test-Path $stamp)
if (-not $stale) {
    $configured = (Get-Item $stamp).LastWriteTime
    $stale = ((Get-Item (Join-Path $native 'CMakeLists.txt')).LastWriteTime -gt $configured) -or
             ((Get-Item (Join-Path $native 'build_profile.json')).LastWriteTime -gt $configured)
}
if ($stale) {
    Invoke-Native $cmake @('-S', $native, '-B', $build, '-DCMAKE_BUILD_TYPE=Debug')
    Invoke-Native $cmake @('-E', 'touch', $stamp)
}
$jobs = if ($env:UMM_BUILD_JOBS) { $env:UMM_BUILD_JOBS } else { '4' }
Invoke-Native $cmake @('--build', $build, '--config', 'Debug', '--parallel', $jobs)

if ($args.Count -gt 0 -and $args[0] -eq '--prepare') {
    Write-Host 'Shared assets staged. Open godot/project.godot in Godot 4.7 or newer.'
    exit 0
}

$godot = Find-Godot
if (-not $godot) {
    Write-Error ('Godot is missing. Download Godot 4.7 (Godot_v4.7.2-stable_win64.exe.zip) from https://godotengine.org, ' +
                 'unzip it into the .tools\godot folder of this repository, or set GODOT_BIN to its .exe.')
}

# Import before launch so a fresh checkout also works.
$code = Invoke-Godot $godot @('--headless', '--path', $project, '--editor', '--import', '--quiet')
if ($code -ne 0) { throw "Godot's import failed (exit $code)" }
exit (Invoke-Godot $godot (@('--path', $project) + [string[]]$args))
