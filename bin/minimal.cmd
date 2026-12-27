@echo off
setlocal EnableExtensions DisableDelayedExpansion

REM ==============================================================================
REM MINIMAL - Windows GUI Launcher
REM Minimal is a GUI-only editor: this always opens the Neovide window.
REM Isolated per-process NVIM_APPNAME=minimal (never alters global CMD/PowerShell)
REM ==============================================================================

set "NVIM_APPNAME=minimal"

if /i "%~1"=="--version" goto :show_version
if /i "%~1"=="-v" goto :show_version
if /i "%~1"=="--help" goto :show_help
if /i "%~1"=="-h" goto :show_help

REM Parse arguments (DisableDelayedExpansion preserves '!' in paths)
set "DIFF_MODE=0"
set "REMAINING="
set "SINGLE_RAW="

:parse_args
if "%~1"=="" goto :after_parse
if /i "%~1"=="--diff" (
  set "DIFF_MODE=1"
  shift
  goto :parse_args
)
if /i "%~1"=="-d" (
  set "DIFF_MODE=1"
  shift
  goto :parse_args
)
set "SINGLE_RAW=%~1"
if defined REMAINING (
  set "REMAINING=%REMAINING% "%~1""
) else (
  set "REMAINING="%~1""
)
shift
goto :parse_args

:after_parse

REM Launched from the Desktop/Start Menu shortcut the working directory is the
REM launcher folder; start in the user profile instead of opening minimal-bin.
if /i "%CD%"=="%LOCALAPPDATA%\minimal-bin" cd /d "%USERPROFILE%"

REM Forward file opens if invoked inside Minimal's integrated terminal drawer
if defined NVIM (
  if not defined REMAINING (
    nvim --server "%NVIM%" --remote-send "<Cmd>lua _G.focus_editor_from_terminal()<CR>" >nul 2>nul
    exit /b 0
  )
  setlocal EnableDelayedExpansion
  for %%A in (%REMAINING%) do (
    set "TARGET_ABS=%%~fA"
    set "TARGET_LUA=!TARGET_ABS:\=/!"
    set "TARGET_LUA=!TARGET_LUA:'=\'!"
    nvim --server "%NVIM%" --remote-send "<Cmd>lua _G.open_file_from_terminal('!TARGET_LUA!')<CR>" >nul 2>nul
  )
  endlocal
  exit /b 0
)

REM Single directory/root argument: cd to it before launching
if not "%SINGLE_RAW%"=="" (
  for %%A in ("%SINGLE_RAW%") do (
    set "TARGET_FULL=%%~fA"
    set "TARGET_DIR=%%~dpA"
    set "TARGET_ATTR=%%~aA"
  )
  if /i "%TARGET_ATTR:~0,1%"=="d" (
    cd /d "%TARGET_FULL%" 2>nul
    set "REMAINING="
  )
)

where neovide.exe >nul 2>nul
if %ERRORLEVEL% NEQ 0 (
  echo Minimal is a GUI-only editor and needs Neovide.
  echo Re-run install.ps1 to install it.
  exit /b 1
)

if "%DIFF_MODE%"=="1" (
  start "" neovide.exe -- -u "%LOCALAPPDATA%\minimal\init.lua" -d %REMAINING%
) else (
  start "" neovide.exe -- -u "%LOCALAPPDATA%\minimal\init.lua" %REMAINING%
)
exit /b 0

:show_version
echo Minimal Code Editor (Windows) - crafted by indiedev
where nvim >nul 2>nul
if %ERRORLEVEL% EQU 0 (
  for /f "delims=" %%V in ('nvim --version ^| findstr /b /c:"NVIM "') do echo %%V
)
exit /b 0

:show_help
echo Minimal Code Editor - The Fluent, Modeless Code Editor for Windows
echo Crafted by indiedev
echo.
echo Minimal is a GUI-only editor: it always opens in Neovide.
echo.
echo Usage:
echo   minimal                     Launch editor (Homescreen / Current folder)
echo   minimal ^<file^>              Open or create file (e.g. minimal main.py)
echo   minimal ^<directory^>         Open directory in editor
echo   minimal --diff ^<f1^> ^<f2^>    Compare two files side-by-side
echo   minimal --version           Show version information
echo   minimal --help              Show this help message
exit /b 0
