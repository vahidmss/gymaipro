param(
  [ValidateSet('backend', 'check', 'web', 'android', 'windows')]
  [string]$Target = 'web',
  [string]$Device = '',
  [string]$ApiHost = ''
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'use-local-node.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path $projectRoot 'backend'
Push-Location $backendRoot
try {
& npm.cmd run check:local
if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL check failed. See backend/.env and docs/LOCAL_SERVER.md.' }
if ($Target -eq 'check') { exit 0 }

$portText = & node -e "require('dotenv').config({quiet:true});process.stdout.write(process.env.PORT||'3001')"
$apiPort = [int]$portText
$healthUrl = "http://127.0.0.1:$apiPort/api/health"
$running = $false
try { $health = Invoke-RestMethod $healthUrl -TimeoutSec 2; $running = $health.service -eq 'gymaipro' } catch {}
if (-not $running) {
  & npm.cmd run build
  if ($LASTEXITCODE -ne 0) { throw 'Backend build failed.' }
  if ($Target -eq 'backend') { & node dist/main.js; exit $LASTEXITCODE }
  $logRoot = Join-Path $backendRoot '.local'
  New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
  $server = Start-Process -FilePath (Get-Command node).Source -ArgumentList 'dist/main.js' -WorkingDirectory $backendRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logRoot 'server.log') -RedirectStandardError (Join-Path $logRoot 'server.error.log') -PassThru
  for ($attempt = 0; $attempt -lt 20; $attempt++) {
    Start-Sleep -Milliseconds 500
    try { $health = Invoke-RestMethod $healthUrl -TimeoutSec 1; if ($health.service -eq 'gymaipro') { $running = $true; break } } catch {}
    if ($server.HasExited) { break }
  }
  if (-not $running) { throw 'Backend did not become ready. See backend/.local/server.error.log.' }
}
if ($Target -eq 'backend') { Write-Host "GymAI backend already running: $healthUrl"; exit 0 }

Set-Location $projectRoot
if (-not $ApiHost) { $ApiHost = if ($Target -eq 'android') { '10.0.2.2' } else { '127.0.0.1' } }
$flutterArgs = @('run', '--dart-define-from-file=.env.local', "--dart-define=API_BASE_URL=http://${ApiHost}:$apiPort/api", "--dart-define=SOCKET_BASE_URL=http://${ApiHost}:$apiPort", "--dart-define=BACKEND_HEALTHCHECK_URL=http://${ApiHost}:$apiPort/api/health")
if ($Device) { $flutterArgs += @('-d', $Device) }
elseif ($Target -eq 'web') { $flutterArgs += @('-d', 'chrome') }
elseif ($Target -eq 'windows') { $flutterArgs += @('-d', 'windows') }
& flutter @flutterArgs
exit $LASTEXITCODE
} finally {
  Pop-Location
}
