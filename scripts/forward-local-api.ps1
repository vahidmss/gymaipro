param([string]$Device = '')
$ErrorActionPreference = 'Stop'
$adbCommand = Get-Command adb -ErrorAction SilentlyContinue
$adbPath = if ($adbCommand) { $adbCommand.Source } else { $null }
if (-not $adbPath) {
  $sdkRoots = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk'))
  foreach ($sdkRoot in $sdkRoots) {
    if (-not $sdkRoot) { continue }
    $candidate = Join-Path $sdkRoot 'platform-tools\adb.exe'
    if (Test-Path -LiteralPath $candidate) { $adbPath = $candidate; break }
  }
}
if (-not $adbPath) { throw 'adb was not found. Set ANDROID_HOME to your Android SDK.' }
$deviceLines = & $adbPath devices
if ($LASTEXITCODE -ne 0) { throw 'Could not list Android devices.' }
$devices = @($deviceLines | ForEach-Object {
  if ($_ -match '^(\S+)\s+device\b') { $Matches[1] }
})
if ($Device) { $devices = @($devices | Where-Object { $_ -eq $Device }) }
if (-not $devices.Count) { throw 'No connected Android device is ready. Start the emulator or connect and authorize a USB device.' }
foreach ($deviceId in $devices) {
  & $adbPath -s $deviceId reverse tcp:3001 tcp:3001
  if ($LASTEXITCODE -ne 0) { throw "Could not forward the local API to $deviceId." }
  Write-Host "GymAI API forwarded on $deviceId (127.0.0.1:3001)."
}
