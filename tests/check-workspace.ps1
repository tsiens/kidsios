$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path

$required = @(
    'Dockerfile',
    'docker-compose.yml',
    'App/Info.plist',
    'Resources/Info.plist',
    'App/CameraViewController.m',
    'scripts/build_ipa.sh',
    'scripts/build-remote.ps1',
    'scripts/install-ios.ps1'
)
foreach ($relative in $required) {
    $path = Join-Path $root $relative
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Missing $relative"
    }
}

$plist = [xml](Get-Content -Raw -LiteralPath (Join-Path $root 'Resources/Info.plist'))
$bundleId = $plist.plist.dict.string | Where-Object { $_ -eq 'com.tsiens.kidsios' }
if (-not $bundleId) {
    throw 'Info.plist must contain the KidsIOS bundle identifier.'
}

if ((Get-Content -Raw -LiteralPath (Join-Path $root '.gitignore')) -notmatch '(?m)^\.env$') {
    throw '.env must be ignored by Git.'
}

$source = Get-Content -Raw -LiteralPath (Join-Path $root 'App/CameraViewController.m')
if ($source -match 'UIImagePickerController') {
    throw 'Avoid UIImagePickerController for the iOS 10 camera target.'
}
if ($source -match 'UIGraphicsImageRenderer') {
    throw 'Avoid UIGraphicsImageRenderer for the iOS 10 target.'
}

Write-Output 'KidsIOS workspace checks passed.'
