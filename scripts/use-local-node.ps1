# Dot-source this file to use the project runtime in the current terminal.
$gymNodeRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'backend/.local/tools/node-v26.13.0-win-x64'
if (Test-Path -LiteralPath (Join-Path $gymNodeRoot 'node.exe')) {
  if (($env:Path -split ';') -notcontains $gymNodeRoot) {
    $env:Path = $gymNodeRoot + ';' + $env:Path
  }
}
$gymNodeVersion = & node -p 'process.versions.node'
if ($LASTEXITCODE -ne 0 -or [version]$gymNodeVersion -lt [version]'26.13.0' -or [version]$gymNodeVersion -ge [version]'27.0.0') {
  throw 'GymAI requires Node 26.13+ LTS. See docs/TOOLCHAIN_UPGRADE.md.'
}
