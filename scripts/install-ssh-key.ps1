param(
    [string]$EnvFile = (Join-Path $PSScriptRoot '..\.env'),
    [string]$PublicKeyFile = ''
)

$ErrorActionPreference = 'Stop'
$python = Get-Command python -ErrorAction SilentlyContinue
if (-not $python) {
    throw 'Python 3 is required for the one-time password-to-key setup.'
}
$previous = $env:PYTHONPATH
try {
    $env:PYTHONPATH = $null
    & $python.Source -c 'import paramiko' 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw 'Python package paramiko is required for the one-time SSH key setup.'
    }
} finally {
    $env:PYTHONPATH = $previous
}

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
$port = if ($settings['BUILD_SSH_PORT']) { [int]$settings['BUILD_SSH_PORT'] } else { 22 }
if (-not $hostName -or -not $userName -or -not $password) {
    throw 'BUILD_HOST, BUILD_USER and BUILD_PASSWORD are required in .env'
}

if (-not $PublicKeyFile) {
    $PublicKeyFile = Join-Path $env:USERPROFILE '.ssh\kidsios-build.pub'
}
$privateKey = $PublicKeyFile -replace '\.pub$', ''
if (-not (Test-Path -LiteralPath $PublicKeyFile)) {
    if (Test-Path -LiteralPath $privateKey) {
        throw "Found $privateKey but no public key. Generate a fresh pair with ssh-keygen."
    }
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $privateKey) | Out-Null
    & ssh-keygen -q -t ed25519 -N '' -C 'kidsios-build' -f $privateKey
    if ($LASTEXITCODE -ne 0) {
        throw 'ssh-keygen failed.'
    }
}

$tempScript = Join-Path ([IO.Path]::GetTempPath()) ('kidsios-key-' + [guid]::NewGuid().ToString('N') + '.py')
$pythonCode = @'
import os
import pathlib
import sys

import paramiko

host = sys.argv[1]
port = int(sys.argv[2])
user = sys.argv[3]
password = os.environ["KIDSIOS_SSH_PASSWORD"]
public_key = pathlib.Path(sys.argv[4]).read_text(encoding="utf-8").strip()

if not public_key.startswith(("ssh-ed25519 ", "ssh-rsa ", "ecdsa-sha2-")):
    raise SystemExit("Unexpected SSH public key format")

command = (
    "umask 077; mkdir -p ~/.ssh; "
    "cat > ~/.ssh/authorized_keys; "
    "chmod 700 ~/.ssh; chmod 600 ~/.ssh/authorized_keys"
)

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect(host, port=port, username=user, password=password, timeout=15)
stdin, stdout, stderr = client.exec_command(command)
stdin.write(public_key + "\n")
stdin.channel.shutdown_write()
status = stdout.channel.recv_exit_status()
if status:
    sys.stderr.write(stderr.read().decode(errors="replace"))
client.close()
raise SystemExit(status)
'@
try {
    Set-Content -LiteralPath $tempScript -Value $pythonCode -Encoding utf8
    $previousPassword = $env:KIDSIOS_SSH_PASSWORD
    $env:KIDSIOS_SSH_PASSWORD = $password
    $previousPath = $env:PYTHONPATH
    $env:PYTHONPATH = $null
    try {
        & $python.Source $tempScript $hostName $port $userName $PublicKeyFile
        if ($LASTEXITCODE -ne 0) {
            throw 'Remote authorized_keys update failed.'
        }
    } finally {
        $env:KIDSIOS_SSH_PASSWORD = $previousPassword
        $env:PYTHONPATH = $previousPath
    }
} finally {
    Remove-Item -LiteralPath $tempScript -Force -ErrorAction SilentlyContinue
}

$gitRoot = Split-Path -Parent (Split-Path -Parent (Get-Command git).Source)
$openSSH = Join-Path $gitRoot 'usr\bin\ssh.exe'
if (-not (Test-Path -LiteralPath $openSSH)) {
    $openSSH = (Get-Command ssh).Source
}
& $openSSH -o BatchMode=yes -o ConnectTimeout=8 -p $port -i $privateKey "$userName@$hostName" 'printf "SSH key login OK: %s\n" "$(hostname)"'
Write-Output "Use $privateKey as BUILD_SSH_KEY in .env"
