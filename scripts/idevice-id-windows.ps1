param(
    [string]$OutputDirectory = 'S:\kidsios-tools\libimobiledevice'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$release = Invoke-RestMethod `
    -Headers @{ 'User-Agent' = 'Codex' } `
    -Uri 'https://api.github.com/repos/libimobiledevice-win32/imobiledevice-net/releases/latest'

$asset = $release.assets |
    Where-Object { $_.name -match '(?i)win.*(?:x64|amd64).*\.(?:zip|msi)$' } |
    Select-Object -First 1
if (-not $asset) {
    $assets = ($release.assets | ForEach-Object { $_.name }) -join ', '
    throw "No Windows x64 asset found. Available assets: $assets"
}

New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$archive = Join-Path $OutputDirectory $asset.name
Invoke-WebRequest `
    -Headers @{ 'User-Agent' = 'Mozilla/5.0' } `
    -Uri $asset.browser_download_url `
    -OutFile $archive

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash
Write-Output "Downloaded $($asset.name) ($($asset.size) bytes, SHA256 $hash)"
Write-Output $archive
