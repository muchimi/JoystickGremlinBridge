#!/usr/bin/env powershell
<#
.SYNOPSIS
    Configures VS Code IntelliSense for MSFS WASM module development

.DESCRIPTION
    Updates the VS Code configuration files to point to the correct MSFS SDK installation location.
    If your MSFS SDK is not in the default location (C:\MSFS SDK), run this script with -SDKPath parameter.

.PARAMETER SDKPath
    Path to the MSFS SDK root directory
    Default: C:\MSFS SDK
    Example: D:\Tools\MSFS SDK

.PARAMETER Verify
    Verifies that the VS Code configuration is correct and SDK is accessible

.EXAMPLE
    .\Setup-VSCode-IntelliSense.ps1
    # Uses default SDK path: C:\MSFS SDK

.EXAMPLE
    .\Setup-VSCode-IntelliSense.ps1 -SDKPath "D:\Tools\MSFS SDK"
    # Uses custom SDK path

.EXAMPLE
    .\Setup-VSCode-IntelliSense.ps1 -Verify
    # Verifies configuration without making changes
#>

param(
    [Parameter(Mandatory=$false)]
    [string]$SDKPath = "C:\MSFS SDK",
    
    [Parameter(Mandatory=$false)]
    [switch]$Verify
)

# Configuration paths
$scriptPath = Split-Path -Parent $MyInvocation.MyCommand.Path
$cppPropsPath = Join-Path $scriptPath ".vscode\c_cpp_properties.json"
$readmePath = Join-Path $scriptPath ".vscode\README.md"

# Normalize SDK path
$SDKPath = $SDKPath.TrimEnd("\")

Write-Host ""
Write-Host "======================================"
Write-Host "VS Code IntelliSense Configuration"
Write-Host "======================================"
Write-Host ""

# Verification function
function Verify-SDKPath {
    param([string]$Path)
    
    $msfsHeader = Join-Path $Path "MSFS SDK\include\MSFS\MSFS.h"
    $simconnectHeader = Join-Path $Path "SimConnect SDK\include\SimConnect.h"
    
    $msfsExists = Test-Path $msfsHeader
    $simconnectExists = Test-Path $simconnectHeader
    
    return @{
        Path = $Path
        MSFS = $msfsExists
        SimConnect = $simconnectExists
        Valid = $msfsExists -and $simconnectExists
    }
}

# Check MSFS SDK installation
Write-Host "Checking MSFS SDK installation..."
Write-Host "SDK Path: $SDKPath"
Write-Host ""

$sdkCheck = Verify-SDKPath $SDKPath

if ($sdkCheck.MSFS) {
    Write-Host "  ✓ MSFS headers found"
} else {
    Write-Host "  ✗ MSFS headers NOT found"
    Write-Host "    Expected: $(Join-Path $SDKPath 'MSFS SDK\include\MSFS\MSFS.h')"
}

if ($sdkCheck.SimConnect) {
    Write-Host "  ✓ SimConnect headers found"
} else {
    Write-Host "  ✗ SimConnect headers NOT found"
    Write-Host "    Expected: $(Join-Path $SDKPath 'SimConnect SDK\include\SimConnect.h')"
}

Write-Host ""

if (-not $sdkCheck.Valid) {
    Write-Host "⚠ Warning: SDK paths not fully accessible"
    Write-Host ""
    Write-Host "Common issues:"
    Write-Host "  1. SDK not installed at specified path"
    Write-Host "  2. SDK installation incomplete"
    Write-Host "  3. File permissions issue"
    Write-Host ""
    Write-Host "Solutions:"
    Write-Host "  1. Install MSFS SDK to default location: C:\MSFS SDK"
    Write-Host "  2. Or, specify correct path: .\Setup-VSCode-IntelliSense.ps1 -SDKPath 'D:\My MSFS SDK'"
    Write-Host "  3. After installing, re-run this script"
    Write-Host ""
    
    if ($Verify) {
        exit 1
    }
}

# Check if VS Code config exists
Write-Host "Checking VS Code configuration..."
if (Test-Path $cppPropsPath) {
    Write-Host "  ✓ VS Code configuration found: $cppPropsPath"
} else {
    Write-Host "  ✗ VS Code configuration NOT found"
    Write-Host "    Expected: $cppPropsPath"
    exit 1
}

Write-Host ""

# If only verifying, exit here
if ($Verify) {
    if ($sdkCheck.Valid) {
        Write-Host "✓ Configuration is valid and ready to use!"
        Write-Host ""
        Write-Host "Next steps:"
        Write-Host "  1. Open workspace in VS Code: code $scriptPath"
        Write-Host "  2. Install recommended extensions when prompted"
        Write-Host "  3. Wait for IntelliSense to scan (30-60 seconds)"
        Write-Host "  4. Build with Ctrl+Shift+B"
        exit 0
    } else {
        Write-Host "✗ Configuration needs update or SDK installation"
        exit 1
    }
}

# Update configuration if SDK path is not default
if ($SDKPath -ne "C:\MSFS SDK") {
    Write-Host "Updating VS Code configuration for custom SDK path..."
    Write-Host "  SDK Path: $SDKPath"
    Write-Host ""
    
    try {
        $cppProps = Get-Content $cppPropsPath -Raw | ConvertFrom-Json
        
        # Create forward-slash paths for JSON
        $sdkPathForward = $SDKPath -replace '\\', '/'
        $msfsInclude = "$sdkPathForward/MSFS SDK/include"
        $msfsIncludeDir = "$sdkPathForward/MSFS SDK/include/MSFS"
        $msfsLegacy = "$sdkPathForward/MSFS SDK/include/MSFS/Legacy"
        $simconnectInclude = "$sdkPathForward/SimConnect SDK/include"
        
        # Update all configurations
        foreach ($config in $cppProps.configurations) {
            $config.includePath = @(
                "`${workspaceFolder}/**",
                $msfsInclude,
                $msfsIncludeDir,
                $msfsLegacy,
                $simconnectInclude
            )
            
            if ($config.browse) {
                $config.browse.path = @(
                    "`${workspaceFolder}",
                    $msfsInclude,
                    $simconnectInclude
                )
            }
        }
        
        # Write back to file
        $cppProps | ConvertTo-Json -Depth 10 | Set-Content $cppPropsPath -Encoding UTF8
        
        Write-Host "  ✓ Updated: c_cpp_properties.json"
        Write-Host ""
        Write-Host "✓ Configuration updated successfully!"
        
    } catch {
        Write-Host "✗ Error updating configuration: $_"
        exit 1
    }
}

Write-Host ""
Write-Host "Setup complete! Next steps:"
Write-Host ""
Write-Host "  1. Reload VS Code"
Write-Host "     - Close and reopen the workspace"
Write-Host "     - Or press: Ctrl+Shift+P > Reload Window"
Write-Host ""
Write-Host "  2. Install recommended extensions"
Write-Host "     - VS Code will prompt you"
Write-Host "     - Main one: 'C++' by Microsoft"
Write-Host ""
Write-Host "  3. Wait for IntelliSense to scan"
Write-Host "     - Watch the status bar for 'IntelliSense' indicator"
Write-Host "     - Initial scan takes 30-60 seconds"
Write-Host ""
Write-Host "  4. Test IntelliSense"
Write-Host "     - Open: Module/Module.cc"
Write-Host "     - Hover over: #include <MSFS/MSFS.h>"
Write-Host "     - Should show no errors and autocomplete should work"
Write-Host ""
Write-Host "  5. Build the project"
Write-Host "     - Press: Ctrl+Shift+B"
Write-Host "     - Select: Build WASM Module (Debug) or Release"
Write-Host ""
Write-Host "For help, see: .vscode/README.md"
Write-Host ""
