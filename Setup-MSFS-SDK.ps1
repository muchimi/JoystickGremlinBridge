#!/usr/bin/env powershell
<#
.SYNOPSIS
    Locates and configures the Microsoft Flight Simulator SDK for the JoystickGremlinBridge project.

.DESCRIPTION
    This script searches for the MSFS SDK in common locations and can:
    - Verify SDK installation
    - Set the MSFS_SDK environment variable
    - Test build prerequisites
    - Display SDK configuration

.PARAMETER SDKPath
    Optional: Specify a custom SDK path instead of searching default locations.

.PARAMETER SetEnvironment
    If specified, sets the MSFS_SDK environment variable persistently.

.PARAMETER Verify
    If specified, verifies the SDK installation and reports any issues.

.PARAMETER ShowConfig
    If specified, displays the current SDK configuration from property files.

.EXAMPLE
    .\Setup-MSFS-SDK.ps1 -Verify
    Checks if the MSFS SDK is installed and accessible.

.EXAMPLE
    .\Setup-MSFS-SDK.ps1 -SDKPath "D:\MSFS2024\SDK" -SetEnvironment
    Sets up with a custom SDK path and makes it permanent.

#>

param(
    [string]$SDKPath = "",
    [switch]$SetEnvironment = $false,
    [switch]$Verify = $false,
    [switch]$ShowConfig = $false
)

$ErrorActionPreference = "Continue"

function Write-Header {
    param([string]$Message)
    Write-Host "`n" -NoNewline
    Write-Host "=" * 60 -ForegroundColor Cyan
    Write-Host $Message -ForegroundColor Cyan
    Write-Host "=" * 60 -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "✓ " -ForegroundColor Green -NoNewline
    Write-Host $Message
}

function Write-Error-Custom {
    param([string]$Message)
    Write-Host "✗ " -ForegroundColor Red -NoNewline
    Write-Host $Message
}

function Write-Warning-Custom {
    param([string]$Message)
    Write-Host "⚠ " -ForegroundColor Yellow -NoNewline
    Write-Host $Message
}

function Write-Info {
    param([string]$Message)
    Write-Host "ℹ " -ForegroundColor Blue -NoNewline
    Write-Host $Message
}

function Test-SDKPath {
    param([string]$Path)
    
    if (-not (Test-Path $Path)) {
        return $false
    }

    # Check for MSFS includes
    $msfsInclude = Join-Path $Path "MSFS SDK\include\MSFS\MSFS.h"
    $simConnectH = Join-Path $Path "MSFS SDK\include\SimConnect.h"
    $simConnectLib = Join-Path $Path "SimConnect SDK\lib\SimConnect.lib"
    $simConnectInclude = Join-Path $Path "SimConnect SDK\include\SimConnect.h"

    return (Test-Path $msfsInclude) -or (Test-Path $simConnectH) -or (Test-Path $simConnectLib) -or (Test-Path $simConnectInclude)
}

function Find-MSFS-SDK {
    Write-Host "Searching for MSFS SDK..." -ForegroundColor Gray

    # Check environment variable first
    if ($env:MSFS_SDK) {
        Write-Info "MSFS_SDK environment variable is set"
        if (Test-SDKPath $env:MSFS_SDK) {
            Write-Success "Found SDK at: $env:MSFS_SDK"
            return $env:MSFS_SDK
        }
        else {
            Write-Warning-Custom "MSFS_SDK environment variable set but SDK not found at: $env:MSFS_SDK"
        }
    }

    # Check default location
    $defaultPath = "C:\MSFS SDK"
    if (Test-SDKPath $defaultPath) {
        Write-Success "Found SDK at: $defaultPath"
        return $defaultPath
    }

    # Check Program Files
    $progFilesPath = Join-Path $env:ProgramFiles "Microsoft Flight Simulator SDK"
    if (Test-SDKPath $progFilesPath) {
        Write-Success "Found SDK at: $progFilesPath"
        return $progFilesPath
    }

    # Check common alternative locations
    $commonPaths = @(
        "D:\MSFS SDK",
        "E:\MSFS SDK",
        "C:\MSFS 2024 SDK",
        "C:\MSFS2024\SDK"
    )

    foreach ($path in $commonPaths) {
        if (Test-SDKPath $path) {
            Write-Success "Found SDK at: $path"
            return $path
        }
    }

    Write-Error-Custom "MSFS SDK not found in standard locations"
    Write-Warning-Custom "Please ensure the MSFS SDK is installed, or specify the path with -SDKPath"
    return ""
}

function Verify-SDK-Installation {
    param([string]$Path)

    Write-Header "MSFS SDK Verification"

    if (-not (Test-Path $Path)) {
        Write-Error-Custom "SDK path does not exist: $Path"
        return $false
    }

    Write-Success "SDK root directory found: $Path"

    # Check MSFS includes
    Write-Host "`nChecking MSFS Includes:" -ForegroundColor Gray
    $msfsIncludePath = Join-Path $Path "MSFS SDK\include"
    if (Test-Path $msfsIncludePath) {
        Write-Success "MSFS include directory: $msfsIncludePath"
        
        $requiredHeaders = @("MSFS\MSFS.h", "MSFS\Legacy\gauges.h", "MSFS\MSFS_WindowsTypes.h", "SimConnect.h")
        foreach ($header in $requiredHeaders) {
            $headerPath = Join-Path $msfsIncludePath $header
            if (Test-Path $headerPath) {
                Write-Success "Found: $header"
            }
            else {
                Write-Warning-Custom "Missing: $header"
            }
        }
    }
    else {
        Write-Error-Custom "MSFS include directory not found: $msfsIncludePath"
    }

    # Check SimConnect SDK
    Write-Host "`nChecking SimConnect SDK:" -ForegroundColor Gray
    $simConnectIncludePath = Join-Path $Path "SimConnect SDK\include"
    $simConnectLibPath = Join-Path $Path "SimConnect SDK\lib"
    
    if (Test-Path $simConnectIncludePath) {
        Write-Success "SimConnect include directory: $simConnectIncludePath"
        
        $simConnectH = Join-Path $simConnectIncludePath "SimConnect.h"
        if (Test-Path $simConnectH) {
            Write-Success "Found: SimConnect.h"
        }
        else {
            Write-Warning-Custom "Missing: SimConnect.h"
        }
    }
    else {
        Write-Error-Custom "SimConnect include directory not found: $simConnectIncludePath"
    }

    if (Test-Path $simConnectLibPath) {
        Write-Success "SimConnect lib directory: $simConnectLibPath"
        
        $simConnectLib = Join-Path $simConnectLibPath "SimConnect.lib"
        if (Test-Path $simConnectLib) {
            Write-Success "Found: SimConnect.lib"
        }
        else {
            Write-Warning-Custom "Missing: SimConnect.lib"
        }
    }
    else {
        Write-Error-Custom "SimConnect lib directory not found: $simConnectLibPath"
    }

    Write-Host ""
    return $true
}

function Set-Environment-Variable {
    param([string]$Path)

    Write-Header "Setting Environment Variable"

    if ([Environment]::Is64BitOperatingSystem) {
        Write-Info "Setting MSFS_SDK for all users..."
        try {
            [Environment]::SetEnvironmentVariable("MSFS_SDK", $Path, "User")
            Write-Success "Environment variable set successfully"
            Write-Info "Variable will be available in new PowerShell sessions and applications"
            Write-Warning-Custom "Visual Studio may need to be restarted to pick up the change"
        }
        catch {
            Write-Error-Custom "Failed to set environment variable: $_"
            Write-Info "Try running PowerShell as Administrator"
            return $false
        }
    }

    return $true
}

function Show-Configuration {
    param([string]$PropsFile)

    if (-not (Test-Path $PropsFile)) {
        Write-Error-Custom "Property file not found: $PropsFile"
        return
    }

    Write-Header "Configuration: $(Split-Path $PropsFile -Leaf)"
    
    [xml]$propsXml = Get-Content $PropsFile
    
    if ($null -eq $propsXml.Project.PropertyGroup) {
        Write-Info "No PropertyGroups found"
        return
    }

    foreach ($prop in $propsXml.Project.PropertyGroup.ChildNodes) {
        if ($prop -is [System.Xml.XmlElement]) {
            Write-Host "$($prop.Name): " -ForegroundColor Gray -NoNewline
            Write-Host "$($prop.InnerText)" -ForegroundColor White
        }
    }
}

function Show-Build-Status {
    Write-Header "Build System Status"

    # Check Visual Studio
    Write-Host "`nVisual Studio Installation:" -ForegroundColor Gray
    $vsPath = "C:\Program Files\Microsoft Visual Studio\2022"
    if (Test-Path $vsPath) {
        Write-Success "Visual Studio 2022 found"
        $editions = Get-ChildItem $vsPath -Directory | Select-Object -ExpandProperty Name
        foreach ($edition in $editions) {
            Write-Info "Edition: $edition"
        }
    }
    else {
        Write-Warning-Custom "Visual Studio 2022 not found in standard location"
    }

    # Check WASM toolchain
    Write-Host "`nWASM Toolchain:" -ForegroundColor Gray
    Write-Info "WASM builds require the MSFS Marketplace build system"
    Write-Info "Local builds with MSFS platform toolset will show toolset errors"
    Write-Info "This is expected - WASM output is generated by the marketplace build system"
}

# Main script logic
Write-Header "MSFS SDK Configuration Tool"

# Determine SDK path
if ($SDKPath) {
    if (-not (Test-Path $SDKPath)) {
        Write-Error-Custom "Specified SDK path does not exist: $SDKPath"
        exit 1
    }
    $sdkLocation = $SDKPath
}
else {
    $sdkLocation = Find-MSFS-SDK
    if (-not $sdkLocation) {
        exit 1
    }
}

# Perform requested operations
if ($ShowConfig) {
    $scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
    Show-Configuration (Join-Path $scriptRoot "MSFS.props")
    Show-Configuration (Join-Path $scriptRoot "SimConnect.props")
}

if ($Verify) {
    Verify-SDK-Installation $sdkLocation
}

if ($SetEnvironment) {
    Set-Environment-Variable $sdkLocation
}

# Show build status
Show-Build-Status

Write-Header "Configuration Complete"
Write-Success "SDK Path: $sdkLocation"
Write-Info "Next steps: Open gremlinex.sln in Visual Studio and build the solution"
Write-Host ""
