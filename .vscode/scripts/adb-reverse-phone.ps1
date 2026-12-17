# Forwards the phone's localhost:3001 to the GymAI API on this PC.
# Skips emulators so a running AVD does not steal the reverse.
$ErrorActionPreference = 'Stop'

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
  Write-Error 'adb was not found on PATH or under Android SDK platform-tools.'
  exit 1
}

$phones = @()
& $adb devices | Select-Object -Skip 1 | ForEach-Object {
  $line = $_.Trim()
  if (-not $line) { return }
  $parts = $line -split '\s+'
  if ($parts.Length -ge 2 -and $parts[1] -eq 'device' -and $parts[0] -notlike 'emulator-*') {
    $phones += $parts[0]
  }
}

if ($phones.Count -ne 1) {
  $found = if ($phones.Count -eq 0) { 'none' } else { $phones -join ', ' }
  Write-Error "Expected exactly one USB phone (emulators ignored). Found: $found"
  exit 1
}

& $adb -s $phones[0] reverse tcp:3001 tcp:3001
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Port 3001 reversed to USB phone $($phones[0])"
