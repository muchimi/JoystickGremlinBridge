@echo off
setlocal
set "GEX_SOURCE=%~dp0..\JoystickGremlin-develop"
set "WASM_BINARY=%~dp0dist\Release\GremlinExModule.wasm"

if not exist "%WASM_BINARY%" (
    echo Release WASM missing. Run Build-Wasm.cmd first. 1>&2
    exit /b 1
)
if not exist "%GEX_SOURCE%\installer\msfs-wasm.ps1" (
    echo MSFS deployment helper missing from the sibling JoystickGremlin-develop checkout. 1>&2
    exit /b 1
)
if not exist "%GEX_SOURCE%\msfs wasm module.zip" (
    echo MSFS package template missing from the sibling JoystickGremlin-develop checkout. 1>&2
    exit /b 1
)

powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%GEX_SOURCE%\installer\msfs-wasm.ps1" -WasmPath "%WASM_BINARY%" -PackageZip "%GEX_SOURCE%\msfs wasm module.zip"
set "DEPLOY_RESULT=%errorlevel%"
if "%DEPLOY_RESULT%"=="2" echo No local MSFS Community folders were found. 1>&2
if "%DEPLOY_RESULT%"=="3" echo Close Microsoft Flight Simulator before deploying. 1>&2
exit /b %DEPLOY_RESULT%
