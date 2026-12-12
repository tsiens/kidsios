param(
    [string]$Ipa = (Join-Path $PSScriptRoot '..\dist\KidsIOS.ipa'),
    [string]$DeviceId = ''
)

$ErrorActionPreference = 'Stop'
$resolvedIpa = (Resolve-Path -LiteralPath $Ipa).Path
$installer = Get-Command ideviceinstaller -ErrorAction SilentlyContinue
if (-not $installer) {
    $candidates = @(
        'C:\Program Files\libimobiledevice\ideviceinstaller.exe',
        'C:\Program Files (x86)\libimobiledevice\ideviceinstaller.exe',
        (Join-Path $env:USERPROFILE 'scoop\shims\ideviceinstaller.exe'),
        (Join-Path $env:USERPROFILE 'scoop\apps\libimobiledevice\current\bin\ideviceinstaller.exe')
    )
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            $installer = [pscustomobject]@{ Source = $candidate }
            break
        }
    }
}

if (-not $installer) {
    throw 'ideviceinstaller is required. Install libimobiledevice for Windows or use Sideloadly once for Socket.'
}
$deviceIdCommand = Get-Command idevice_id -ErrorAction SilentlyContinue
if (-not $deviceIdCommand) {
    throw 'idevice_id is required to select the USB-connected iPhone.'
}

$devices = @(& $deviceIdCommand.Source -l 2>$null)
if ($DeviceId) {
    if ($devices -notcontains $DeviceId) {
        throw "Device $DeviceId is not connected over USB."
    }
    $udid = $DeviceId
} elseif ($devices.Count -eq 1) {
    $udid = $devices[0]
} else {
    throw "Expected exactly one iPhone over USB. Connected: $($devices -join ', ')"
}

& $installer.Source -u $udid -i $resolvedIpa
if ($LASTEXITCODE -ne 0) {
    throw "Installation failed with exit code $LASTEXITCODE"
}
Write-Output "Installed $resolvedIpa on $udid"
