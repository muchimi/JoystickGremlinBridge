@echo off
setlocal
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0Publish-Installer.ps1"
exit /b %errorlevel%
