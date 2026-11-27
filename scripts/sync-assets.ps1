# Sync branding assets: whitelabel asset set + FemboyClub overrides.
# server/assets is what Caddy serves at /stoat-assets (badges, sounds, app icons).

param(
  [string]$Root = "D:\FemboyClub"
)

$ErrorActionPreference = "Stop"

$srcWhitelabel = Join-Path $Root "assets"
$gen = Join-Path $Root "branding\out"
$dst = Join-Path $Root "server\assets"

if (-not (Test-Path $srcWhitelabel)) { throw "missing whitelabel assets: $srcWhitelabel" }
New-Item -ItemType Directory -Force -Path $dst | Out-Null

# base set
robocopy $srcWhitelabel $dst /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }

# our brand overrides
$web = Join-Path $dst "web"
New-Item -ItemType Directory -Force -Path $web | Out-Null
if (Test-Path (Join-Path $gen "wordmark.svg")) { Copy-Item (Join-Path $gen "wordmark.svg") $web -Force }
if (Test-Path (Join-Path $gen "icon.ico"))     { Copy-Item (Join-Path $gen "icon.ico") $web -Force }
if (Test-Path (Join-Path $gen "logo-192.png")) { Copy-Item (Join-Path $gen "logo-192.png") (Join-Path $web "android-chrome-192x192.png") -Force }
if (Test-Path (Join-Path $gen "logo-512.png")) { Copy-Item (Join-Path $gen "logo-512.png") (Join-Path $web "android-chrome-512x512.png") -Force }
if (Test-Path (Join-Path $gen "maskable-512.png")) { Copy-Item (Join-Path $gen "maskable-512.png") (Join-Path $web "masking-512x512.png") -Force }
if (Test-Path (Join-Path $gen "monochrome.svg")) { Copy-Item (Join-Path $gen "monochrome.svg") $web -Force }

Write-Host "Assets synced -> $dst" -ForegroundColor Green