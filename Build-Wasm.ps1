[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Debug',

    [switch]$Clean
)

$ErrorActionPreference = 'Stop'
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere -PathType Leaf)) {
    throw 'Visual Studio Installer was not found. Install Visual Studio 2022 with Desktop development with C++.'
}

$installation = & $vswhere -latest -products '*' -version '[17.0,18.0)' `
    -requires Microsoft.VisualStudio.Workload.NativeDesktop Microsoft.VisualStudio.Component.VC.Tools.x86.x64 `
    -property installationPath
if (-not $installation) {
    throw 'Visual Studio 2022 with Desktop development with C++ and the x64/x86 C++ build tools was not found.'
}

$msbuild = Join-Path $installation 'MSBuild/Current/Bin/MSBuild.exe'
$solution = Join-Path $PSScriptRoot 'gremlinex.sln'
$target = 'Build'
if ($Clean) {
    $target = 'Clean'
}

& $msbuild $solution /nologo /m "/t:$target" "/p:Configuration=$Configuration" /p:Platform=x64 /p:PostBuildEventUseInBuild=false
exit $LASTEXITCODE
