# Starts the local GymAI NestJS API against the server database.
# The database is reached through an SSH tunnel on 127.0.0.1:5433.
# Nest loads backend/.env.local.dev-prod before .env, so this process
# does not use the local Postgres on port 5432.
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
. (Join-Path $root 'scripts\use-local-node.ps1')

$api = Join-Path $root 'backend'
$envFile = Join-Path $api '.env.local.dev-prod'
$logRoot = Join-Path $api '.local'
$pidMarker = Join-Path $logRoot 'server-db.pid'
$health = 'http://127.0.0.1:3001/api/health/ready'

function Test-Listen([int] $Port) {
  $conn = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
  if ($conn) { return $true }
  $client = New-Object System.Net.Sockets.TcpClient
  try {
    $connect = $client.ConnectAsync('127.0.0.1', $Port)
    return $connect.Wait(400) -and $client.Connected
  } catch {
    return $false
  } finally {
    $client.Dispose()
  }
}

function Test-GymBackend {
  try {
    $response = Invoke-RestMethod -Uri $health -TimeoutSec 3
    return $response.service -eq 'gymaipro' -and $response.status -eq 'ok' -and $response.database -eq 'ok'
  } catch {
    return $false
  }
}

function Get-ListenerPid([int] $Port) {
  $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue |
    Select-Object -First 1
  if ($listener) { return [int]$listener.OwningProcess }
  $rows = @(& netstat.exe -ano -p tcp | ForEach-Object {
    if ($_ -match "^\s*TCP\s+127\.0\.0\.1:$Port\s+0\.0\.0\.0:0\s+\S+\s+(\d+)\s*$") { [int]$Matches[1] }
  } | Sort-Object -Unique)
  if ($rows.Count -eq 1) { return $rows[0] }
  return $null
}

if (-not (Test-Path -LiteralPath $envFile)) {
  Write-Error 'Missing backend/.env.local.dev-prod. Copy backend/.env.local.dev-prod.example and set DATABASE_URL to 127.0.0.1:5433/gymaipro.'
  exit 1
}

$envText = Get-Content -Raw -Path $envFile
if ($envText -notmatch 'DATABASE_URL=.+@127\.0\.0\.1:5433/') {
  Write-Error 'backend/.env.local.dev-prod must point DATABASE_URL at 127.0.0.1:5433.'
  exit 1
}
if ($envText -match 'DATABASE_URL=[^\r\n]*CHANGE_ME') {
  Write-Error 'Replace CHANGE_ME in backend/.env.local.dev-prod with the real gymaipro_app database password from /etc/gymaipro/env.'
  exit 1
}

if (Test-Listen 5433) {
  Write-Host 'Database tunnel already listening on 127.0.0.1:5433'
} else {
  Write-Host 'Opening SSH tunnel to the server database on 127.0.0.1:5433'
  Start-Process -FilePath 'ssh' -ArgumentList @(
    '-p', '9011',
    '-L', '5433:127.0.0.1:5432',
    '-N',
    '-o', 'ExitOnForwardFailure=yes',
    '-o', 'ServerAliveInterval=30',
    'root@87.248.156.175'
  )
  $tunnelUp = $false
  for ($i = 0; $i -lt 45; $i++) {
    Start-Sleep -Seconds 1
    if (Test-Listen 5433) {
      $tunnelUp = $true
      break
    }
  }
  if (-not $tunnelUp) {
    Write-Error 'SSH tunnel did not open on port 5433. Finish the login in the SSH window, then launch again.'
    exit 1
  }
  Write-Host 'Database tunnel is listening on 127.0.0.1:5433'
}

$alive = Test-GymBackend
if (-not $alive -and (Test-Listen 3001)) {
  for ($i = 0; $i -lt 12; $i++) {
    Start-Sleep -Seconds 1
    if (Test-GymBackend) {
      $alive = $true
      break
    }
  }
  if (-not $alive) {
    Write-Error 'Port 3001 is occupied by a process that is not responding as GymAI ready. Check backend/.local/server.error.log.'
    exit 1
  }
}

$nodeExe = (Get-Command node).Source
$distMain = Join-Path $api 'dist\main.js'

function Test-BuildRequired {
  if (-not (Test-Path -LiteralPath $distMain)) { return $true }
  $distTime = (Get-Item -LiteralPath $distMain).LastWriteTimeUtc
  $srcDir = Join-Path $api 'src'
  $newestSrc = Get-ChildItem -Path $srcDir -Recurse -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTimeUtc -Descending |
    Select-Object -First 1
  if ($newestSrc -and $newestSrc.LastWriteTimeUtc -gt $distTime) { return $true }
  return $false
}

if ($alive) {
  $ownerPid = Get-ListenerPid 3001
  $started = $null
  if ($ownerPid) {
    $started = (Get-Process -Id $ownerPid -ErrorAction SilentlyContinue).StartTime
  }
  $envWritten = (Get-Item -LiteralPath $envFile).LastWriteTime
  $distWritten = if (Test-Path -LiteralPath $distMain) { (Get-Item -LiteralPath $distMain).LastWriteTime } else { [datetime]::MinValue }
  $recordedPid = if (Test-Path -LiteralPath $pidMarker) { (Get-Content -Raw -LiteralPath $pidMarker).Trim() } else { '' }
  $matchesServerDbMode = $ownerPid -and ($recordedPid -eq [string]$ownerPid)

  if ($matchesServerDbMode -and $started -and $started -ge $envWritten -and $started -ge $distWritten -and -not (Test-BuildRequired)) {
    Write-Host 'GymAI backend already running on :3001 (server database)'
    exit 0
  }

  Write-Host 'Restarting GymAI backend so it uses backend/.env.local.dev-prod and the latest build'
  if ($ownerPid) {
    Stop-Process -Id $ownerPid -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
  }

  if (Test-BuildRequired) {
    Push-Location $api
    try {
      & npm.cmd run build
      if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } finally {
      Pop-Location
    }
  }

  New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
  $process = Start-Process -FilePath $nodeExe -ArgumentList ('"' + $distMain + '"') -WorkingDirectory $api -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logRoot 'server.log') -RedirectStandardError (Join-Path $logRoot 'server.error.log') -PassThru
  for ($i = 0; $i -lt 40; $i++) {
    Start-Sleep -Milliseconds 1500
    if (Test-GymBackend) {
      Set-Content -LiteralPath $pidMarker -Value $process.Id -NoNewline
      Write-Host "GymAI backend ready on :3001 (pid $($process.Id), server database)"
      exit 0
    }
    if ($process.HasExited) { break }
  }
  Write-Error 'GymAI backend did not become ready on :3001 after restart. See backend/.local/server.error.log.'
  exit 1
}

if (Test-BuildRequired) {
  Write-Host 'GymAI backend not reachable - building and starting it (server database)'
  Push-Location $api
  try {
    & npm.cmd run build
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }
} else {
  Write-Host 'GymAI backend not reachable - starting latest build (server database)'
}

if (-not (Test-Path -LiteralPath $distMain)) {
  Write-Error 'Backend build did not produce backend/dist/main.js.'
  exit 1
}

New-Item -ItemType Directory -Force -Path $logRoot | Out-Null
$process = Start-Process -FilePath $nodeExe -ArgumentList ('"' + $distMain + '"') -WorkingDirectory $api -WindowStyle Hidden -RedirectStandardOutput (Join-Path $logRoot 'server.log') -RedirectStandardError (Join-Path $logRoot 'server.error.log') -PassThru

for ($i = 0; $i -lt 40; $i++) {
  Start-Sleep -Milliseconds 1500
  if (Test-GymBackend) {
    Set-Content -LiteralPath $pidMarker -Value $process.Id -NoNewline
    Write-Host "GymAI backend ready on :3001 (pid $($process.Id), server database)"
    exit 0
  }
  if ($process.HasExited) { break }
}

Write-Error 'GymAI backend did not become ready on :3001. See backend/.local/server.error.log.'
exit 1
