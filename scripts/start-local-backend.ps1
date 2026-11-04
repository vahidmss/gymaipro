# Uses the same project-local Node LTS runtime as the IDE pre-launch task.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'use-local-node.ps1')
$gymBackendRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'backend'
Push-Location $gymBackendRoot
try {
  & npm.cmd run start:dev
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
