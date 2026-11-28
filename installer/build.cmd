@echo off
setlocal
set "BUILD_SCRIPT=%~dp0Build-Installer.ps1"
if not exist "%BUILD_SCRIPT%" set "BUILD_SCRIPT=%~dp0..\..\..\JoystickGremlinBridge\installer\Build-Installer.ps1"
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%BUILD_SCRIPT%" %*
exit /b %errorlevel%
