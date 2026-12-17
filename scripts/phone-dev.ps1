<#
.SYNOPSIS
  Run Flutter app on connected USB Android phone using local GymAI backend (http://127.0.0.1:3001/api).
#>

$ErrorActionPreference = 'Stop'

# 1. Locate adb
$adbCommand = Get-Command adb -ErrorAction SilentlyContinue
$adb = if ($adbCommand) { $adbCommand.Source } else { $null }
if (-not $adb) {
  $sdkRoots = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))
  foreach ($sdkRoot in $sdkRoots) {
    if (-not $sdkRoot) { continue }
    $candidate = Join-Path $sdkRoot 'platform-tools\adb.exe'
    if (Test-Path -LiteralPath $candidate) {
      $adb = $candidate
      break
    }
  }
}
if (-not $adb) {
  Write-Error 'adb.exe not found! Ensure Android SDK platform-tools is installed or adb is in PATH.'
  exit 1
}

Write-Host "Using adb: $adb" -ForegroundColor Gray

# 2. Detect connected physical USB phone (ignore emulators)
$phones = @()
& $adb devices | Select-Object -Skip 1 | ForEach-Object {
  $line = $_.Trim()
  if (-not $line) { return }
  $parts = $line -split '\s+'
  if ($parts.Length -ge 2 -and $parts[1] -eq 'device' -and $parts[0] -notlike 'emulator-*') {
    $phones += $parts[0]
  }
}

if ($phones.Count -eq 0) {
  Write-Error 'No USB Android phone detected. Connect the phone and enable USB Debugging.'
  exit 1
}
if ($phones.Count -gt 1) {
  Write-Error "More than one USB Android phone detected ($($phones -join ', ')). Disconnect extras and retry."
  exit 1
}

$phoneId = $phones[0]
Write-Host "Found USB phone: $phoneId" -ForegroundColor Green

# 3. Setup port forwarding (reverse)
Write-Host "Forwarding phone localhost:3001 -> PC 127.0.0.1:3001 via USB..." -ForegroundColor Cyan
& $adb -s $phoneId reverse tcp:3001 tcp:3001
if ($LASTEXITCODE -ne 0) {
  Write-Error "adb reverse failed with exit code $LASTEXITCODE."
  exit $LASTEXITCODE
}
Write-Host "Port 3001 reversed successfully on $phoneId." -ForegroundColor Green

# 4. Launch Flutter targeting local GymAI API
Write-Host "Starting GymAI Pro on $phoneId with local backend (http://127.0.0.1:3001/api)..." -ForegroundColor Yellow
& flutter run -d $phoneId `
  --dart-define=API_BASE_URL=http://127.0.0.1:3001/api `
  --dart-define=SOCKET_BASE_URL=http://127.0.0.1:3001 `
  --dart-define=BACKEND_HEALTHCHECK_URL=http://127.0.0.1:3001/api/health/ready `
  --dart-define=FIREBASE_PUSH_ENABLED=false `
  --dart-define=ONLINE_PAYMENT_ENABLED=false `
  --dart-define=OPENAI_USE_PROXY=true
exit $LASTEXITCODE
