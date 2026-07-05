@echo off
setlocal
cd /d "%~dp0"

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\main.ps1" %*

if errorlevel 1 (
  echo.
  echo Script finished with error. Press any key to close...
  pause >nul
)