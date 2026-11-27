# Start the FemboyClub stack.
# Usage: powershell -File scripts\start.ps1 [-Domain "..."] [-Build]

param(
  [string]$Domain = "femboyclub.91-216-46-204.sslip.io",
  [switch]$Build,
  [switch]$SkipConfig
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$serverDir = Join-Path $root "server"

Set-Location $serverDir

# 0. Docker present?
docker info 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host "Docker недоступен. Запусти Docker Desktop или сначала install-docker.ps1." -ForegroundColor Red
  exit 1
}

# 1. Config + assets
if (-not $SkipConfig -and -not (Test-Path "Revolt.toml")) {
  & (Join-Path $PSScriptRoot "generate-config.ps1") -Domain $Domain
}
& (Join-Path $PSScriptRoot "sync-assets.ps1") | Out-Null

# 2. MinIO data dir on D:
New-Item -ItemType Directory -Force -Path (Join-Path $serverDir "data\minio") | Out-Null

# 3. Bring the stack up
$composeArgs = @("-f", "compose.yml", "-f", "compose.override.yml", "up", "-d")
if ($Build) { $composeArgs += "--build" }

Write-Host "Запуск стека (первый запуск качает ~2 ГБ образов)..." -ForegroundColor Cyan
docker compose @composeArgs
if ($LASTEXITCODE -ne 0) { throw "docker compose up failed" }

Write-Host ""
Write-Host "Ждём Caddy и сертификат..." -ForegroundColor Cyan
Start-Sleep -Seconds 10
docker compose logs --tail 20 caddy

# 4. Total attachment quota: 30 GB on the MinIO bucket
Write-Host "Ставим общую квоту 30 ГБ на бакет..." -ForegroundColor Cyan
docker compose run --rm --entrypoint sh createbuckets -c `
  "mc alias set m http://minio:9000 minioautumn minioautumn >/dev/null && mc quota set m/revolt-uploads --size 30GB" 2>$null
if ($LASTEXITCODE -eq 0) { Write-Host "Квота 30 ГБ применена." -ForegroundColor Green }
else { Write-Warning "Квоту MinIO поставить не удалось — сделай это вручную (docs\QUOTAS.md)." }

Write-Host ""
Write-Host "=========================================" -ForegroundColor Green
Write-Host " FemboyClub: https://$Domain" -ForegroundColor Green
Write-Host "=========================================" -ForegroundColor Green
Write-Host "Статус:  docker compose ps" -ForegroundColor DarkGray
Write-Host "Логи:    docker compose logs -f api" -ForegroundColor DarkGray
Write-Host "Инвайт:  scripts\create-invite.ps1" -ForegroundColor DarkGray