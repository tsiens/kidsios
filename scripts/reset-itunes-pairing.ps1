param(
    [string]$PairingRoot = 'C:\ProgramData\Apple\Lockdown'
)

$ErrorActionPreference = 'Stop'
$resolvedRoot = (Resolve-Path -LiteralPath $PairingRoot).Path
if ($resolvedRoot -ne 'C:\ProgramData\Apple\Lockdown') {
    throw "Unexpected pairing directory: $resolvedRoot"
}

$backup = Join-Path $env:USERPROFILE (
    'Documents\Codex\2026-12-11\ipsw-lockdown-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
)
New-Item -ItemType Directory -Force -Path $backup | Out-Null

$pairingFiles = Get-ChildItem -LiteralPath $resolvedRoot -File |
    Where-Object { $_.Name -match '\.plist(?:\.tmp)?$' -and $_.Name -ne 'SystemConfiguration.plist' }
foreach ($file in $pairingFiles) {
    Copy-Item -LiteralPath $file.FullName -Destination (
        Join-Path $backup ($file.Name + '.backup')
    )
}

Get-Service -Name 'Apple Mobile Device Service' -ErrorAction Stop |
    Stop-Service -Force
foreach ($file in $pairingFiles) {
    Remove-Item -LiteralPath $file.FullName -Force
}
Start-Service -Name 'Apple Mobile Device Service'

Write-Output "Pairing files moved to: $backup"
Write-Output 'Unlock the iPhone, reconnect USB, then tap Trust and enter the passcode.'
