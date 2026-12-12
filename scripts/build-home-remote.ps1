$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$settings = @{}
foreach ($line in Get-Content -LiteralPath (Join-Path $root '.env')) {
    if ($line -match '^([A-Z_]+)=(.*)$') { $settings[$matches[1]] = $matches[2] }
}
$key = $settings['BUILD_SSH_KEY']
$identity = if ($key -match '^[A-Za-z]:\\') { '/' + $key.Substring(0,1).ToLowerInvariant() + '/' + $key.Substring(3).Replace('\','/') } else { $key }
$port = if ($settings['BUILD_SSH_PORT']) { $settings['BUILD_SSH_PORT'] } else { '22' }
$remote = $settings['BUILD_USER'] + '@' + $settings['BUILD_HOST']
$repo = $settings['BUILD_REPO']
$gitRoot = Split-Path -Parent (Split-Path -Parent (Get-Command git).Source)
$ssh = Join-Path $gitRoot 'usr\bin\ssh.exe'
$scp = Join-Path $gitRoot 'usr\bin\scp.exe'
$sshArgs = @('-o','BatchMode=yes','-o','ConnectTimeout=10','-p',$port,'-i',$identity)
$scpArgs = @('-o','BatchMode=yes','-o','ConnectTimeout=10','-P',$port,'-i',$identity)
& $ssh @sshArgs $remote "mkdir -p '$repo/KidsHome' '$repo/dist'"
if ($LASTEXITCODE -ne 0) { throw 'Could not prepare remote directory.' }
& $scp @scpArgs (Join-Path $root 'KidsHome\Makefile') (Join-Path $root 'KidsHome\control') (Join-Path $root 'KidsHome\KidsHome.plist') (Join-Path $root 'KidsHome\KidsHome.xm') "${remote}:$repo/KidsHome/"
if ($LASTEXITCODE -ne 0) { throw 'Could not upload plugin source.' }
$command = "set -e; docker run --rm -v '$repo`:/project' kidsios-builder:10.3 bash -lc 'set -e; umask 022; mkdir -p /tmp/kidshome; cp /project/KidsHome/Makefile /project/KidsHome/control /project/KidsHome/KidsHome.plist /project/KidsHome/KidsHome.xm /tmp/kidshome/; cd /tmp/kidshome; make package; cp packages/*.deb /project/dist/KidsHome.deb'"
& $ssh @sshArgs $remote $command
if ($LASTEXITCODE -ne 0) { throw 'Plugin build failed.' }
& $scp @scpArgs "${remote}:$repo/dist/KidsHome.deb" (Join-Path $root 'dist\KidsHome.deb')
if ($LASTEXITCODE -ne 0) { throw 'Could not download plugin.' }
Write-Output 'Built dist/KidsHome.deb'
