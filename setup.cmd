@echo off
rem ============================================================
rem  Spine AI Sandbox - one-step setup
rem  Usage:  setup.cmd "D:\path\to\your\Spine"
rem          setup.cmd "D:\path\to\your\Spine" "D:\SpineAISandbox"
rem ============================================================
setlocal
if "%~1"=="" (
  echo.
  echo   Usage: setup.cmd "PATH_TO_YOUR_SPINE" [TARGET_DIR]
  echo   Example: setup.cmd "D:\Spine" "D:\SpineAISandbox"
  echo.
  exit /b 1
)
if "%~2"=="" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-isolated.ps1" -Source "%~1"
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-isolated.ps1" -Source "%~1" -Target "%~2"
)
endlocal
