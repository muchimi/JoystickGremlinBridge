@echo off
setlocal
set "WASM_CONFIGURATION=%~1"
if not defined WASM_CONFIGURATION set "WASM_CONFIGURATION=Release"
if /I not "%WASM_CONFIGURATION%"=="Release" if /I not "%WASM_CONFIGURATION%"=="Debug" (
    echo Usage: %~nx0 [Release^|Debug]
    exit /b 1
)

powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%~dp0Build-Wasm.ps1" -Configuration "%WASM_CONFIGURATION%"
exit /b %errorlevel%
