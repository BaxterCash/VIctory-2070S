@echo off
rem Makes every shader and every pipeline ahead of time, with the same settings a start uses,
rem and then stops: the game is not started. Fixes missing objects and stutter while shaders
rem are made during play ("dropped ... without a host pipeline" in the log).
rem Keep this file beside victory-tuned.exe and game_scarlett_master.exe: the NVIDIA driver keeps
rem what it compiled per program path, so the preload must run from the exe you play with.
rem Once per new build or new graphics driver. CPU-heavy, maybe 30 to 60 minutes; closed early,
rem the next run goes on from where it stopped.
setlocal
set "EXE=%~dp0victory-tuned.exe"
if not exist "%EXE%" (
  echo Not found: %EXE%
  pause
  exit /b 1
)
"%EXE%" play --preload-only
echo.
pause
