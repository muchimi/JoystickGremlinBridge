# WASM module for Joystick Gremlin Ex

This module lets Joystick Gremlin Ex interface with Microsoft Flight Simulator 2020 and 2024.

## Install in MSFS 2024

Close the simulator, run **GremlinEx-WASM-MSFS2024-Setup.exe**, and confirm the
Community folder shown by Setup. Setup checks the Microsoft Store and Steam
MSFS 2024 configurations, including custom package paths. If you need to choose
the folder yourself, open **Marketplace > My Library > Settings** in MSFS 2024
to find it. Select the existing Community or Community2024 folder. Setup puts
the complete package in its gremlinex-module subfolder.

Launch the simulator again and check **Marketplace > My Library > Community**.

## Build the WASM module

In Visual Studio Installer, select **Desktop development with C++** and
**C++ Clang tools for Windows** for Visual Studio 2022. Install the MSFS 2024
SDK with its Visual Studio 2022 platform toolset. The `MSFS2024` toolset invokes
the SDK's bundled Clang and WASM linker.

Open the bridge folder in VS Code. Use **Terminal > Run Task** to choose
**Build WASM Module (Debug)** or **Build WASM Module (Release)**. The tasks find
Visual Studio 2022 automatically and write `GremlinExModule.wasm` under
`dist/Debug` or `dist/Release` without copying it into the simulator.
The Release build also stages the WASM in `../JoystickGremlin-develop/dist/wasm`
for the GremlinEx portable package and installer.

To run the same build from PowerShell, use `./Build-Wasm.ps1 -Configuration Release`.

## Build and deploy from Command Prompt

Run these commands from the bridge checkout.

```cmd
Build-Wasm.cmd
Deploy-Wasm.cmd
```

The build defaults to Release. Pass `Debug` to build a Debug binary. The deploy command uses the Release
binary and the package template from the sibling GEX checkout. With MSFS closed, it updates the detected MSFS 2020 and 2024 Community folders and regenerates the manifest and layout for the new module.

## Build the installer

After a Release build, run `installer\build.cmd` from the bridge repository root
in Command Prompt, or run `Build-Wasm-Installer.cmd` from the sibling GEX
checkout's `dist\wasm` folder. Inno Setup 6 or 7 is required. From PowerShell,
run this from the bridge repository root.

```powershell
.\installer\Build-Installer.ps1
```

The script uses `dist\Release\GremlinExModule.wasm` from the bridge checkout
and takes the package assets from the archive in the sibling GEX checkout.
It regenerates `layout.json` and writes `GremlinEx-WASM-MSFS2024-Setup.exe` and
`GremlinEx-WASM-<version>.zip` to the bridge checkout's `dist\Release` folder.
Both contain the same MSFS package. Use `-WasmPath` or `-PackageZip` to override
the inputs.
Set `ISCC_EXE` or use `-IsccPath` if the compiler is installed in a custom location.

The installer and MSFS manifest use the version compiled into the WASM from
`Module.hh`. For an existing installation, Setup requires a newer WASM file
timestamp and rejects older module versions. A legacy WASM without the version
marker is checked by timestamp.

## Publish a release

Build the Release WASM and run `installer\build.cmd` to create both artifacts.
Sign in with GitHub CLI (`gh auth login`), then run `installer\push.cmd` from
the bridge repository root. It verifies the built files and publishes them to
the bridge's GitHub `origin` under `v<version>`, using the version embedded in
the WASM. If the release is missing, it creates it. A new tag targets the
commit recorded by the installer build, which must already be on GitHub. Existing assets with
matching checksums are reused.

## Manual installation

For MSFS 2020 or 2024, extract the package archive and copy the gremlinex-module
folder into the simulator's Community folder while the simulator is closed.
