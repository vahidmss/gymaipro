# Picks the only connected physical Android phone and writes its Flutter
# device id into .vscode/launch.json before a USB launch starts.
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$launchPath = Join-Path $root '.vscode\launch.json'

Push-Location $root
try {
  $raw = & flutter devices --machine 2>&1 | Out-String
  if ($LASTEXITCODE -ne 0) {
    Write-Error "flutter devices failed: $raw"
    exit 1
  }
} finally {
  Pop-Location
}

$trimmed = $raw.Trim()
$jsonStart = $trimmed.IndexOf('[')
$jsonEnd = $trimmed.LastIndexOf(']')
if ($jsonStart -lt 0 -or $jsonEnd -lt $jsonStart) {
  Write-Error "Unexpected output from flutter devices --machine: $trimmed"
  exit 1
}

$jsonArray = $trimmed.Substring($jsonStart, $jsonEnd - $jsonStart + 1)
$devices = @((ConvertFrom-Json "{`"items`":$jsonArray}").items)
$phones = @(
  $devices | Where-Object {
    [string]$_.targetPlatform -like 'android-*' -and $_.emulator -eq $false
  }
)

if ($phones.Count -eq 0) {
  Write-Error 'No USB Android phone found. Connect the device, enable USB debugging, then try again.'
  exit 1
}
if ($phones.Count -gt 1) {
  $list = ($phones | ForEach-Object { "$($_.name) ($($_.id))" }) -join ', '
  Write-Error "More than one USB phone is connected. Disconnect extras or stop emulators. Found: $list"
  exit 1
}

$deviceId = [string]$phones[0].id
$deviceName = [string]$phones[0].name
Write-Host "USB Flutter device: $deviceName ($deviceId)"

if (-not (Test-Path -LiteralPath $launchPath)) {
  Write-Error "Missing $launchPath"
  exit 1
}

$utf8 = New-Object System.Text.UTF8Encoding $false
$lines = [System.IO.File]::ReadAllLines($launchPath, $utf8)
# Match Persian prefix "گوشی" using Unicode escapes so Windows PowerShell 5.1 stays BOM-independent.
$phonePrefix = [string]::new([char[]]@(0x06AF, 0x0648, 0x0634, 0x06CC))
$namePattern = '"name":\s*"' + [regex]::Escape($phonePrefix)
$updated = 0

for ($i = 0; $i -lt $lines.Length; $i++) {
  if ($lines[$i] -notmatch $namePattern) { continue }
  for ($j = $i + 1; $j -lt [Math]::Min($i + 12, $lines.Length); $j++) {
    if ($lines[$j] -match '^\s*"deviceId":\s*".*"') {
      $lines[$j] = ($lines[$j] -replace '"deviceId":\s*"[^"]*"', "`"deviceId`": `"$deviceId`"")
      $updated++
      break
    }
  }
}

if ($updated -eq 0) {
  Write-Error 'Could not find deviceId fields for phone launch configurations in launch.json.'
  exit 1
}

[System.IO.File]::WriteAllLines($launchPath, $lines, $utf8)
Write-Host "Updated $updated phone launch configuration(s)."
