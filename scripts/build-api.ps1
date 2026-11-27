# Build FemboyClub API image (delta) with recovery-code support.
# Two stages:
#   1) base image: compiles the whole Rust workspace (~10-30 min first time)
#   2) api image: copies revolt-delta into a distroless runtime
#
# Usage: powershell -File scripts\build-api.ps1

param(
  [string]$Root = "D:\FemboyClub"
)

$ErrorActionPreference = "Stop"
$backend = Join-Path $Root "backend"

docker info 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) { throw "Docker недоступен. Запусти Docker Desktop." }

Push-Location $backend
try {
  Write-Host "1/2 Сборка базового образа (Rust workspace)..." -ForegroundColor Cyan
  Write-Host "Это долго: 10-30 минут, ~6 ГБ временного места." -ForegroundColor DarkGray
  docker build -t femboyclub/base:local -f Dockerfile .
  if ($LASTEXITCODE -ne 0) { throw "сборка base образа не удалась" }

  Write-Host "2/2 Сборка API-образа..." -ForegroundColor Cyan
  docker build -t femboyclub/api:local -f crates/delta/Dockerfile --build-arg BASE_IMAGE=femboyclub/base:local .
  if ($LASTEXITCODE -ne 0) { throw "сборка api-образа не удалась" }

  Write-Host ""
  Write-Host "Готово: femboyclub/api:local" -ForegroundColor Green
  Write-Host "Перезапуск API: cd server; docker compose -f compose.yml -f compose.override.yml -f compose.api.yml up -d api" -ForegroundColor DarkGray
} finally {
  Pop-Location
}