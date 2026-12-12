param(
    [string]$EnvFile = (Join-Path $PSScriptRoot '..\.env'),
    [string]$KeyPath = (Join-Path $env:USERPROFILE '.ssh\id_ed25519')
)

$ErrorActionPreference = 'Stop'
$resolvedEnv = (Resolve-Path -LiteralPath $EnvFile).Path
$settings = @{}
foreach ($line in Get-Content -LiteralPath $resolvedEnv) {
    if ($line -match '^([A-Z_]+)=(.*)$') {
        $settings[$matches[1]] = $matches[2]
    }
}

$hostName = $settings['BUILD_HOST']
$userName = $settings['BUILD_USER']
$password = $settings['BUILD_PASSWORD']
if (-not $hostName -or -not $userName -or -not $password) {
    throw 'BUILD_HOST, BUILD_USER and BUILD_PASSWORD are required in .env'
}

$keyDirectory = Split-Path -Parent $KeyPath
New-Item -ItemType Directory -Force -Path $keyDirectory | Out-Null
if (-not (Test-Path -LiteralPath $KeyPath)) {
    ssh-keygen -t ed25519 -N '' -C 'kidsios-build' -f $KeyPath
}

$publicKey = (Get-Content -Raw -LiteralPath ($KeyPath + '.pub')).Trim()
$deployKey = Join-Path $keyDirectory 'kidsios-build.pub'
if (-not (Test-Path -LiteralPath $deployKey)) {
    Set-Content -LiteralPath $deployKey -Value $publicKey -Encoding ascii
}

$python = @'
import os
import pathlib
import sys

import paramiko

host = sys.argv[1]
user = sys.argv[2]
password = os.environ["KIDSIOS_SSH_PASSWORD"]
public_key = pathlib.Path(sys.argv[3]).read_text(encoding="ascii").strip()
command = (
    "umask 077; mkdir -p ~/.ssh; touch ~/.ssh/authorized_keys; "
    "grep -qxF " + repr(public_key) +
    " ~/.ssh/authorized_keys || printf '%s\\n' " + repr(public_key) +
    " >> ~/.ssh/authorized_keys; chmod 700 ~/.ssh; chmod 600 ~/.ssh/authorized_keys"
)

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect(host, username=user, password=password, timeout=15)
stdin, stdout, stderr = client.exec_command(command)
exit_status = stdout.channel.recv_exit_status()
if exit_status:
    sys.stderr.write(stderr.read().decode())
client.close()
sys.exit(exit_status)
'@

$tempScript = Join-Path ([IO.Path]::GetTempPath()) 'kidsios-install-key.py'
Set-Content -LiteralPath $tempScript -Value $python -Encoding utf8
$previous = $env:KIDSIOS_SSH_PASSWORD
try {
    $env:KIDSIOS_SSH_PASSWORD = $password
    $output = & python $tempScript $hostName $userName ($KeyPath + '.pub') 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw ($output -join [Environment]::NewLine)
    }
} finally {
    $env:KIDSIOS_SSH_PASSWORD = $previous
    Remove-Item -LiteralPath $tempScript -Force -ErrorAction SilentlyContinue
}

ssh -o BatchMode=yes -o ConnectTimeout=8 -i $KeyPath "$userName@$hostName" 'printf "SSH key login OK on %s\n" "$(hostname)"'
Write-Output "SSH key installed. Update BUILD_SSH_KEY in .env to: $KeyPath"
