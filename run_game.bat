@echo off
rem ---------------------------------------------------------------------------
rem  Neon Rush launcher
rem  Starts the game with the Godot 4.8 executable that sits next to this folder.
rem ---------------------------------------------------------------------------
setlocal
set "GAME_DIR=%~dp0"
rem Drop the trailing backslash: a quoted path ending in \ would escape the quote
rem on the Godot command line.
if "%GAME_DIR:~-1%"=="\" set "GAME_DIR=%GAME_DIR:~0,-1%"
set "GODOT=%GAME_DIR%\..\Godot_v4.8-stable_win64.exe"

if not exist "%GODOT%" (
    echo [!] Godot executable not found at:
    echo     "%GODOT%"
    echo     Put Godot_v4.8-stable_win64.exe next to the neon_rush folder,
    echo     or open project.godot from the Godot project manager instead.
    pause
    exit /b 1
)

echo Launching Neon Rush...
"%GODOT%" --path "%GAME_DIR%" %*
if errorlevel 1 pause
endlocal