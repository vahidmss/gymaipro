# Stop only the healthy GymAI service on the project's local port.
$ErrorActionPreference = 'Stop'
$client = New-Object System.Net.Sockets.TcpClient
try {
  $connect = $client.ConnectAsync('127.0.0.1', 3001)
  $listening = $connect.Wait(500) -and $client.Connected
} catch { $listening = $false }
finally { $client.Dispose() }
if (-not $listening) { Write-Host 'GymAI backend is already stopped.'; exit 0 }
$health = Invoke-RestMethod 'http://127.0.0.1:3001/api/health' -TimeoutSec 8
if ($health.service -ne 'gymaipro') { throw 'Port 3001 belongs to another service; nothing was stopped.' }
$owners = @(& netstat.exe -ano -p tcp | ForEach-Object {
  # Match the bound endpoint; Windows can label this row CLOSED even while
  # the health request above succeeds. Do not include client connections.
  if ($_ -match '^\s*TCP\s+127\.0\.0\.1:3001\s+0\.0\.0\.0:0\s+\S+\s+(\d+)\s*$') { [int]$Matches[1] }
} | Sort-Object -Unique)
if ($owners.Count -ne 1) {
  # Windows can briefly omit the bound row. Only fall back to one exact entry
  # point in this workspace, after the live service identity check above.
  $backendEntry = Join-Path (Split-Path $PSScriptRoot -Parent) 'backend\dist\main'
  $entryPattern = '(?:^|[\s"])' + [regex]::Escape($backendEntry) + '(?:\.js)?(?:\s|"|$)'
  $candidates = @(Get-CimInstance Win32_Process -Filter "Name='node.exe'" | Where-Object { $_.CommandLine -match $entryPattern })
  if ($candidates.Count -ne 1) { throw 'Could not uniquely identify this workspace GymAI process; nothing was stopped.' }
  $owners = @([int]$candidates[0].ProcessId)
}
$owner = Get-CimInstance Win32_Process -Filter "ProcessId=$($owners[0])"
if ($owner.Name -ne 'node.exe' -or $owner.CommandLine -notmatch 'dist[\\/]main(?:\.js)?(?:\s|$|\")') {
  throw 'The listener is not the expected NestJS process; nothing was stopped.'
}
Stop-Process -Id $owners[0] -ErrorAction Stop
Write-Host 'GymAI backend stopped. You can now run npm.cmd run start:dev.'
