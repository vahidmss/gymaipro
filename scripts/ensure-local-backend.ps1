# Used by IDE pre-launch tasks. Starts only GymAI; never stops a port owner.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'use-local-node.ps1')
$projectRoot = Split-Path -Parent $PSScriptRoot
$backendRoot = Join-Path $projectRoot 'backend'
$healthUrl = 'http://127.0.0.1:3001/api/health'

function Test-GymBackend {
  try {
    $health = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 2
    return $health.service -eq 'gymaipro' -and $health.status -eq 'ok' -and $health.database -eq 'ok'
  } catch { return $false }
}

function Test-ApiPort {
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $connect = $client.ConnectAsync('127.0.0.1', 3001)
    return $connect.Wait(500) -and $client.Connected
  } catch { return $false }
  finally { $client.Dispose() }
}

if (Test-GymBackend) {
  Write-Host 'GymAI backend already ready: http://127.0.0.1:3001/api'
  exit 0
}

# An existing process may be mid-startup. Give it time rather than replacing it.
if (Test-ApiPort) {
  for ($attempt = 0; $attempt -lt 12; $attempt++) {
    Start-Sleep -Milliseconds 500
    if (Test-GymBackend) {
      Write-Host 'GymAI backend is ready.'
      exit 0
    }
  }
  throw 'Port 3001 is occupied but GymAI is not ready. Check backend/.local/server.error.log and the process using this port.'
}

Push-Location $backendRoot
try {
  if (-not (Test-Path -LiteralPath '.env')) {
    throw 'backend/.env is missing. Configure PostgreSQL as described in docs/LOCAL_SERVER.md.'
  }
  $configJson = & node -e "require('dotenv').config({quiet:true});console.log(JSON.stringify({port:Number(process.env.PORT||3000),prefix:process.env.API_PREFIX||'api'}))"
  if ($LASTEXITCODE -ne 0) { throw 'Could not read backend configuration. Install backend dependencies first.' }
  $config = $configJson | ConvertFrom-Json
  if ($config.port -ne 3001 -or $config.prefix -ne 'api') {
    throw 'IDE local profiles expect PORT=3001 and API_PREFIX=api in backend/.env.'
  }
  & npm.cmd run check:local
  if ($LASTEXITCODE -ne 0) { throw 'PostgreSQL is not ready. Fix the reported database connection issue before running Flutter.' }
  & npm.cmd run build
  if ($LASTEXITCODE -ne 0) { throw 'GymAI backend build failed.' }
  if (-not (Test-Path -LiteralPath 'dist\main.js')) {
    throw 'Backend build did not produce dist/main.js. Check tsconfig.build.json.'
  }

  # Recheck after the build in case another Run task started the server first.
  if (Test-GymBackend) { Write-Host 'GymAI backend is ready.'; exit 0 }
  if (Test-ApiPort) { throw 'Port 3001 became occupied during the build. Run again once GymAI is ready.' }

  $logRoot = Join-Path $backendRoot '.local'
  New-Item -ItemType Directory -Path $logRoot -Force | Out-Null
  $entryPoint = Join-Path $backendRoot 'dist\main.js'
  $server = Start-Process -FilePath (Get-Command node).Source -ArgumentList ('"' + $entryPoint + '"') -WorkingDirectory $backendRoot -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logRoot 'server.log') -RedirectStandardError (Join-Path $logRoot 'server.error.log') -PassThru
  for ($attempt = 0; $attempt -lt 30; $attempt++) {
    Start-Sleep -Milliseconds 500
    if (Test-GymBackend) {
      Write-Host "GymAI backend ready on :3001 (PID $($server.Id))."
      exit 0
    }
    if ($server.HasExited) { break }
  }
  throw 'GymAI did not become ready. See backend/.local/server.error.log.'
} finally {
  Pop-Location
}
