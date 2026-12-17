<#
.SYNOPSIS
  Open SSH tunnel to GymAI Pro VPS PostgreSQL (local port 5433 -> VPS:5432).
  Keep this terminal open while running the local backend against the server database.
#>

$hostIp = '87.248.156.175'
$port = '9011'
$user = 'root'

Write-Host "Connecting SSH tunnel to GymAI Pro Database ($user@${hostIp}:$port)..." -ForegroundColor Cyan
Write-Host "Forwarding local port 5433 -> VPS 127.0.0.1:5432 (database: gymaipro)" -ForegroundColor Gray
Write-Host "Keep this terminal window open while working! (Press Ctrl+C to stop)" -ForegroundColor Yellow

ssh -p $port -L 5433:127.0.0.1:5432 -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 "${user}@${hostIp}"
