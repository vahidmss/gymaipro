# Build GymAI Pro for Web / PWA (strictly public config only — zero backend secrets)
# Usage (from repo root):
#   1) Copy env.web.example.json -> env.web.json and set HTTPS API_BASE_URL
#   2) .\scripts\build-web.ps1
#      .\scripts\build-web.ps1 -BaseHref "/"          # subdomain root (app.gymaipro.ir)
#      .\scripts\build-web.ps1 -BaseHref "/app/"       # subfolder (gymaipro.ir/app/) — default

param(
  [string]$BaseHref = "/app/"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

if (-not $BaseHref.EndsWith("/")) { $BaseHref = "$BaseHref/" }
if (-not $BaseHref.StartsWith("/")) { $BaseHref = "/$BaseHref" }

$EnvFile = Join-Path $Root "env.web.json"
if (-not (Test-Path $EnvFile)) {
  Write-Error @"
env.web.json not found.
Copy env.web.example.json to env.web.json and set HTTPS API_BASE_URL and SOCKET_BASE_URL.
NEVER place OPENAI_API_KEY, SMS credentials, ZIBAL keys, JWT secrets, or SERVICE_ROLE in env.web.json.
"@
}

# Security gate: abort if forbidden backend secrets exist in env.web.json or API_BASE_URL is non-HTTPS
$envJson = Get-Content -Raw -Path $EnvFile | ConvertFrom-Json
$forbiddenKeys = @("OPENAI_API_KEY", "SMS_API_USERNAME", "SMS_API_PASSWORD", "ZIBAL_MERCHANT_ID", "ZIBAL_API_KEY", "JWT_SECRET", "JWT_REFRESH_SECRET", "SERVICE_ROLE")
foreach ($key in $forbiddenKeys) {
  if ($null -ne $envJson.PSObject.Properties[$key] -and -not [string]::IsNullOrWhiteSpace([string]$envJson.$key)) {
    Write-Error "SECURITY BLOCK: Forbidden secret '$key' detected in env.web.json. All AI/SMS/Payment calls must route through the NestJS backend."
  }
}
if ([string]::IsNullOrWhiteSpace([string]$envJson.API_BASE_URL) -or -not ([string]$envJson.API_BASE_URL).StartsWith("https://")) {
  Write-Error "SECURITY BLOCK: API_BASE_URL in env.web.json must be a valid https:// URL for release builds."
}

Write-Host "Building Flutter web (release) base-href=$BaseHref ..."
flutter build web `
  --release `
  --base-href $BaseHref `
  --dart-define-from-file=env.web.json `
  --dart-define=OPENAI_USE_PROXY=true `
  --no-wasm-dry-run

Write-Host ""
Write-Host "Done. Output: build\web"

if ($BaseHref -eq "/") {
  Copy-Item -Force (Join-Path $Root "web\.htaccess.root") (Join-Path $Root "build\web\.htaccess") -ErrorAction SilentlyContinue
  if (-not (Test-Path (Join-Path $Root "build\web\.htaccess"))) {
    @"
<IfModule mod_rewrite.c>
  RewriteEngine On
  RewriteBase /
  RewriteCond %{REQUEST_FILENAME} !-f
  RewriteCond %{REQUEST_FILENAME} !-d
  RewriteRule ^ index.html [L]
</IfModule>
"@ | Set-Content -Path (Join-Path $Root "build\web\.htaccess") -Encoding UTF8
  }
} else {
  Copy-Item -Force (Join-Path $Root "web\.htaccess") (Join-Path $Root "build\web\.htaccess")
}

Write-Host "Copied .htaccess for base-href $BaseHref"
Write-Host "Deploy build\web to: https://gymaipro.ir$BaseHref"
Write-Host "Ensure NestJS backend & Cloudflare OpenAI Relay are deployed and healthy."

if (Get-Command python -ErrorAction SilentlyContinue) {
  Write-Host "Creating Linux-friendly zip (forward slashes) ..."
  python (Join-Path $Root "scripts\zip-web-release.py")
  if ($LASTEXITCODE -ne 0) {
    Write-Error "zip-web-release.py failed"
  }
}
