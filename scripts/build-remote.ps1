param(
    [string]$EnvFile = (Join-Path $PSScriptRoot '..\.env')
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$resolvedEnv = (Resolve-Path -LiteralPath $EnvFile).Path
$settings = @{}
foreach ($line in Get-Content -LiteralPath $resolvedEnv) {
    if ($line -match '^([A-Z_]+)=(.*)$') {
        $settings[$matches[1]] = $matches[2]
    }
}

$hostName = $settings['BUILD_HOST']
$userName = $settings['BUILD_USER']
$repo = $settings['BUILD_REPO']
$port = if ($settings['BUILD_SSH_PORT']) { $settings['BUILD_SSH_PORT'] } else { '22' }
$key = $settings['BUILD_SSH_KEY']
if (-not $hostName -or -not $userName -or -not $repo) {
    throw 'BUILD_HOST, BUILD_USER and BUILD_REPO are required in .env'
}
if (-not $key) {
    throw 'Run scripts/ssh-setup.ps1 first, then set BUILD_SSH_KEY in .env to the generated private key.'
}

$buildHttpProxy = $settings['BUILD_HTTP_PROXY']
$buildHttpsProxy = $settings['BUILD_HTTPS_PROXY']
$githubHttpProxy = $settings['GITHUB_HTTP_PROXY']
$githubHttpsProxy = $settings['GITHUB_HTTPS_PROXY']

$gitRoot = Split-Path -Parent (Split-Path -Parent (Get-Command git).Source)
$sshExe = Join-Path $gitRoot 'usr\bin\ssh.exe'
$scpExe = Join-Path $gitRoot 'usr\bin\scp.exe'
if (-not (Test-Path -LiteralPath $sshExe) -or -not (Test-Path -LiteralPath $scpExe)) {
    throw 'Git for Windows OpenSSH (ssh.exe and scp.exe) is required.'
}
$identity = if ($key -match '^[A-Za-z]:\\') {
    '/' + $key.Substring(0,1).ToLowerInvariant() + '/' + $key.Substring(3).Replace('\','/')
} else {
    $key
}

$files = Get-ChildItem -LiteralPath $root -Recurse -Force -File | Where-Object {
    $_.FullName -notmatch '\\.git\\|\\.ssh\\|\\.theos\\|\\packages\\|\\dist\\|\\work\\|\\cache\\|\\artifacts\\|\\\$out\\|\\__pycache__\\' -and
    ($_.Name -notmatch '^\.env($|\.)' -or $_.Name -eq '.env.example') -and
    $_.Extension -notin @('.p12', '.pfx', '.pem', '.key', '.mobileprovision')
}

$tempArchive = Join-Path ([IO.Path]::GetTempPath()) 'kidsios-source.tar.gz'
if (Test-Path -LiteralPath $tempArchive) {
    Remove-Item -LiteralPath $tempArchive -Force
}

$stage = Join-Path ([IO.Path]::GetTempPath()) ('kidsios-upload-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
try {
    foreach ($file in $files) {
        $relative = $file.FullName.Substring($root.Length).TrimStart('\')
        $destination = Join-Path $stage $relative
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destination) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $destination
    }
    tar -czf $tempArchive -C $stage .
    $remote = "$userName@$hostName"
    $sshArgs = @('-o','BatchMode=yes','-o','ConnectTimeout=10','-p',$port,'-i',$identity)
    $scpArgs = @('-o','BatchMode=yes','-o','ConnectTimeout=10','-P',$port,'-i',$identity)
    & $scpExe @scpArgs $tempArchive "${remote}:/tmp/kidsios-source.tar.gz"
    if ($LASTEXITCODE -ne 0) {
        throw 'Source upload failed.'
    }
    $remoteCommand = @"
set -e
mkdir -p '$repo'
tar -xzf /tmp/kidsios-source.tar.gz -C '$repo'
chmod -R a+rX '$repo/control'
cd '$repo'
export BUILD_HTTP_PROXY='$buildHttpProxy'
export BUILD_HTTPS_PROXY='$buildHttpsProxy'
export GITHUB_HTTP_PROXY='$githubHttpProxy'
export GITHUB_HTTPS_PROXY='$githubHttpsProxy'
docker compose up --build --abort-on-container-exit --exit-code-from builder
"@
    & $sshExe @sshArgs $remote $remoteCommand
    if ($LASTEXITCODE -ne 0) {
        throw "Remote Docker build failed with exit code $LASTEXITCODE."
    }
    New-Item -ItemType Directory -Force -Path (Join-Path $root 'dist') | Out-Null
    & $scpExe @scpArgs "${remote}:$repo/dist/KidsIOS.ipa" (Join-Path $root 'dist\KidsIOS.ipa')
    if ($LASTEXITCODE -ne 0) {
        throw 'IPA download failed.'
    }
    Write-Output "Built $(Join-Path $root 'dist\KidsIOS.ipa')"
} finally {
    Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $tempArchive -Force -ErrorAction SilentlyContinue
}
