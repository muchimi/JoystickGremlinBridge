[CmdletBinding()]
param(
    [string]$PackageZip,
    [string]$WasmPath,
    [string]$IsccPath = $env:ISCC_EXE
)

$ErrorActionPreference = 'Stop'
if (-not (Get-Command Get-FileHash -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1')
}
$outputDir = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\dist\Release'))
if (-not $WasmPath) {
    $WasmPath = Join-Path $outputDir 'GremlinExModule.wasm'
}
if (-not (Test-Path -LiteralPath $WasmPath -PathType Leaf)) {
    throw "WASM file not found at '$WasmPath'. Build the bridge in Release or pass -WasmPath."
}
$WasmPath = (Resolve-Path -LiteralPath $WasmPath).ProviderPath
$wasmHelper = Join-Path $PSScriptRoot '..\..\JoystickGremlin-develop\installer\msfs-wasm.ps1'
$moduleVersion = & $wasmHelper -ReadVersion -WasmPath $WasmPath
if ($LASTEXITCODE -ne 0) { throw 'Could not read the compiled WASM version.' }

if (-not $PackageZip) {
    $PackageZip = Join-Path $PSScriptRoot '..\..\JoystickGremlin-develop\msfs wasm module.zip'
}
$PackageZip = (Resolve-Path -LiteralPath $PackageZip).ProviderPath

if (-not $IsccPath) {
    $IsccPath = (Get-Command ISCC.exe -CommandType Application -ErrorAction SilentlyContinue |
        Select-Object -First 1).Source
}
if (-not $IsccPath) {
    foreach ($base in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, "$env:LOCALAPPDATA\Programs")) {
        foreach ($version in '7', '6') {
            $candidate = Join-Path $base "Inno Setup $version\ISCC.exe"
            if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                $IsccPath = $candidate
                break
            }
        }
        if ($IsccPath) { break }
    }
}
if (-not $IsccPath) {
    throw 'Install Inno Setup 6 or 7, or specify the compiler with -IsccPath.'
}

$stageRoot = Join-Path $outputDir ('installer-' + [guid]::NewGuid().ToString('N'))
Add-Type -AssemblyName System.IO.Compression.FileSystem
New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null
try {
    [IO.Compression.ZipFile]::ExtractToDirectory($PackageZip, $stageRoot)
    $packages = @(Get-ChildItem -LiteralPath $stageRoot -File -Recurse -Filter 'manifest.json' |
        Where-Object { $_.Directory.Name -eq 'gremlinex-module' } |
        ForEach-Object Directory)
    if ($packages.Count -ne 1) {
        throw 'The archive must contain exactly one gremlinex-module package folder.'
    }
    $packageDir = $packages[0].FullName
    $manifestPath = Join-Path $packageDir 'manifest.json'
    $layoutPath = Join-Path $packageDir 'layout.json'
    $modulePath = Join-Path $packageDir 'modules\GremlinExModule.wasm'
    foreach ($file in $manifestPath, $layoutPath) {
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            throw "The package is missing $file"
        }
    }
    [IO.Directory]::CreateDirectory((Split-Path -Parent $modulePath)) | Out-Null
    Copy-Item -LiteralPath $WasmPath -Destination $modulePath -Force

    $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
    $manifest.package_version = $moduleVersion
    [IO.File]::WriteAllText($manifestPath, ($manifest | ConvertTo-Json -Depth 10), [Text.UTF8Encoding]::new($false))

    $packageFiles = Get-ChildItem -LiteralPath $packageDir -File -Recurse | Sort-Object FullName
    $content = @($packageFiles |
        Where-Object { $_.FullName -notin $manifestPath, $layoutPath } |
        ForEach-Object {
            [ordered]@{
                path = $_.FullName.Substring($packageDir.Length + 1).Replace('\', '/')
                size = $_.Length
                date = $_.LastWriteTimeUtc.ToFileTimeUtc()
            }
        })
    $layout = [ordered]@{ content = $content } | ConvertTo-Json -Depth 4
    [IO.File]::WriteAllText($layoutPath, $layout, [Text.UTF8Encoding]::new($false))

    $zipName = "GremlinEx-WASM-$moduleVersion.zip"
    $zipPath = Join-Path $stageRoot $zipName
    $zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $packageFiles) {
            $entry = 'gremlinex-module/' + $file.FullName.Substring($packageDir.Length + 1).Replace('\', '/')
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $file.FullName, $entry) | Out-Null
        }
    } finally {
        $zip.Dispose()
    }

    & $IsccPath "/DPackageDir=$packageDir" "/DPackageVersion=$moduleVersion" "/O$stageRoot" (Join-Path $PSScriptRoot 'GremlinExWasm.iss')
    if ($LASTEXITCODE -ne 0) {
        throw "Inno Setup compiler failed with exit code $LASTEXITCODE."
    }
    $installerName = 'GremlinEx-WASM-MSFS2024-Setup.exe'
    $installerPath = Join-Path $stageRoot $installerName
    $recordPath = Join-Path $stageRoot 'wasm-release.json'
    $commit = $null
    if (Get-Command git -CommandType Application -ErrorAction SilentlyContinue) {
        $commit = git -C $PSScriptRoot rev-parse --verify --quiet HEAD
    }
    $record = [ordered]@{
        version = $moduleVersion
        commit = $commit
        wasmHash = (Get-FileHash -LiteralPath $modulePath).Hash
        zipHash = (Get-FileHash -LiteralPath $zipPath).Hash
        installerHash = (Get-FileHash -LiteralPath $installerPath).Hash
    }
    [IO.File]::WriteAllText($recordPath, ($record | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $installerPath -Destination (Join-Path $outputDir $installerName) -Force
    Move-Item -LiteralPath $zipPath -Destination (Join-Path $outputDir $zipName) -Force
    Move-Item -LiteralPath $recordPath -Destination (Join-Path $outputDir 'wasm-release.json') -Force
    Write-Output "Built $installerName and $zipName in $outputDir."
} finally {
    $stageRoot = [IO.Path]::GetFullPath($stageRoot)
    if ([IO.Path]::GetDirectoryName($stageRoot) -eq $outputDir -and
            [IO.Path]::GetFileName($stageRoot) -match '^installer-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $stageRoot -Recurse -Force
    }
}
