@echo off
rem Windows: double-click to build, stage and start the game (see README.md).
rem Arguments pass through, e.g. run_godot.bat --prepare
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\run_godot.ps1" %*
set "status=%errorlevel%"
if not "%status%"=="0" if not defined CI pause
exit /b %status%
