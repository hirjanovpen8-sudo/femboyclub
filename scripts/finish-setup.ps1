# Один скрипт на всё после перезагрузки:
# установка Docker Desktop -> конфиг -> запуск стека -> проверка -> инвайт -> браузер.
# Запускать от администратора:  powershell -ExecutionPolicy Bypass -File scripts\finish-setup.ps1

param(
  [string]$Domain = "femboyclub.91-216-46-204.sslip.io",
  [switch]$SkipBuild,
  [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host "Нужны права администратора." -ForegroundColor Red
  exit 1
}

function HaveDocker {
  docker version 2>$null | Out-Null
  return $LASTEXITCODE -eq 0
}

Write-Host "=== 0. Проверка WSL2 ===" -ForegroundColor Cyan
$wslStatus = wsl --status 2>&1 | Out-String
Write-Host ($wslStatus.Trim())
if ($wslStatus -match "не включ|not enabled|WSL2") {
  Write-Host "WSL2 ещё не активен. Перезагрузись и запусти этот скрипт снова." -ForegroundColor Yellow
  exit 2
}

Write-Host "=== 1. Docker Desktop ===" -ForegroundColor Cyan
if (-not (HaveDocker)) {
  & (Join-Path $PSScriptRoot "install-docker.ps1")
  if ($LASTEXITCODE -ne 0) { Write-Warning "install-docker завершился с кодом $LASTEXITCODE" }

  Write-Host "Ждём docker (до 5 минут)..." -ForegroundColor Cyan
  $deadline = (Get-Date).AddMinutes(5)
  while ((Get-Date) -lt $deadline -and -not (HaveDocker)) { Start-Sleep -Seconds 6 }
}

if (-not (HaveDocker)) {
  Write-Host "Docker так и не поднялся. Открой Docker Desktop вручную, дождись 'Engine running' и запусти скрипт снова." -ForegroundColor Red
  exit 3
}
Write-Host ("Docker: " + (docker version --format '{{.Server.Version}}')) -ForegroundColor Green

Write-Host "=== 2. Конфиг ===" -ForegroundColor Cyan
if (-not (Test-Path (Join-Path $root "server\Revolt.toml"))) {
  & (Join-Path $PSScriptRoot "generate-config.ps1") -Domain $Domain
} else {
  Write-Host "Revolt.toml уже есть, секреты сохраняются." -ForegroundColor Green
}

Write-Host "=== 3. Запуск стека ===" -ForegroundColor Cyan
$startArgs = @("-Domain", $Domain)
if (-not $SkipBuild) { $startArgs += "-Build" }
& (Join-Path $PSScriptRoot "start.ps1") @startArgs

Write-Host "=== 4. Проверка ===" -ForegroundColor Cyan
& (Join-Path $PSScriptRoot "verify.ps1") -Domain $Domain
$verifyExit = $LASTEXITCODE

Write-Host "=== 5. Инвайт ===" -ForegroundColor Cyan
try {
  & (Join-Path $PSScriptRoot "create-invite.ps1") -Domain $Domain | Tee-Object -Variable inviteOut
} catch {
  Write-Warning "Инвайт не создан: $($_.Exception.Message)"
}

if (-not $NoBrowser) {
  Write-Host "Открываю $Domain ..." -ForegroundColor Cyan
  Start-Process "https://$Domain"
}

Write-Host ""
if ($verifyExit -eq 0) {
  Write-Host "Готово. Сайт: https://$Domain" -ForegroundColor Green
} else {
  Write-Host "Стек поднят, но проверка нашла проблемы ($verifyExit). Смотри логи:" -ForegroundColor Yellow
  Write-Host "  cd D:\FemboyClub\server; docker compose logs --tail 100 caddy api" -ForegroundColor DarkGray
}