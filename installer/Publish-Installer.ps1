$ErrorActionPreference = 'Stop'
if (-not (Get-Command Get-FileHash -ErrorAction SilentlyContinue)) {
    Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility\Microsoft.PowerShell.Utility.psd1')
}
$bridge = Split-Path -Parent $PSScriptRoot
$releaseDir = Join-Path $bridge 'dist\Release'
$recordPath = Join-Path $releaseDir 'wasm-release.json'
if (-not (Test-Path -LiteralPath $recordPath -PathType Leaf)) {
    throw 'Run installer\build.cmd before publishing.'
}
$record = Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json
$version = $record.version
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid build version. Run installer\build.cmd again.' }

$tag = "v$version"
$zipPath = Join-Path $releaseDir "GremlinEx-WASM-$version.zip"
$installer = Join-Path $releaseDir 'GremlinEx-WASM-MSFS2024-Setup.exe'
$hashes = @{
    (Join-Path $releaseDir 'GremlinExModule.wasm') = $record.wasmHash
    $zipPath = $record.zipHash
    $installer = $record.installerHash
}
foreach ($file in $hashes.Keys) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf) -or (Get-FileHash -LiteralPath $file).Hash -ne $hashes[$file]) {
        throw "Missing or changed build file '$file'. Run installer\build.cmd before publishing."
    }
}

$gh = (Get-Command gh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $gh) { throw 'Install GitHub CLI and sign in with gh auth login before publishing.' }
$remote = git -C $bridge remote get-url --push origin
if ($LASTEXITCODE -ne 0 -or $remote -notmatch '^(?:https://github\.com/|ssh://git@github\.com/|git@github\.com:)(?<repo>[\w.-]+/[\w.-]+?)(?:\.git)?/?$') {
    throw 'The bridge origin push URL must point to a GitHub repository.'
}
$repo = $Matches.repo
$files = @($zipPath, $installer)
$release = & $gh release view $tag --repo $repo --json assets,isDraft
if ($LASTEXITCODE -ne 0) {
    if ($record.commit -notmatch '^[a-f0-9]{40}$') { throw 'Rebuild from a Git checkout to create a release tag.' }
    & $gh release create $tag @files --repo $repo --target $record.commit --title "GremlinEx WASM $version" --notes "GremlinEx WASM module $version."
    if ($LASTEXITCODE -ne 0) { throw "Could not create GitHub release $tag in $repo." }
    return
}

$release = $release | ConvertFrom-Json
$pending = foreach ($file in $files) {
    $name = Split-Path -Leaf $file
    $published = $release.assets | Where-Object name -eq $name
    if (-not $published) { $file; continue }
    if ($published.digest -ne ('sha256:' + $hashes[$file])) {
        throw "Release $tag already has a different '$name' asset. Publish the new build with a new version."
    }
}
if ($pending) {
    & $gh release upload $tag @pending --repo $repo
    if ($LASTEXITCODE -ne 0) { throw "Could not upload assets to $repo release $tag." }
}
if ($release.isDraft) {
    & $gh release edit $tag --repo $repo --draft=false
    if ($LASTEXITCODE -ne 0) { throw "Could not publish draft release $tag in $repo." }
}
Write-Output "$repo release $tag has both build assets."
