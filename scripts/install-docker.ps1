# Install Docker Desktop (WSL2 backend) on Windows 10/11.
# Run AFTER rebooting from scripts\install-prereqs.ps1.

$ErrorActionPreference = "Stop"

function Test-Admin {
  $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

Write-Host "Проверка WSL..." -ForegroundColor Cyan
$wslOk = $false
try {
  $wslStatus = wsl --status 2>&1
  Write-Host ($wslStatus | Out-String)
  $wslOk = $true
} catch { }

if (-not $wslOk) {
  Write-Warning "WSL ещё не активен. Сначала перезагрузись после install-prereqs.ps1."
}

Write-Host "Установка Docker Desktop через winget..." -ForegroundColor Cyan
try {
  winget install --id Docker.DockerDesktop -e --accept-package-agreements --accept-source-agreements --silent
} catch {
  Write-Warning "winget не сработал: $($_.Exception.Message)"
  Write-Host "Скачай вручную: https://www.docker.com/products/docker-desktop/" -ForegroundColor Yellow
}

$dockerExe = "C:\Program Files\Docker\Docker\Docker Desktop.exe"
if (Test-Path $dockerExe) {
  Write-Host "Запуск Docker Desktop..." -ForegroundColor Cyan
  Start-Process $dockerExe | Out-Null
  Write-Host "Ждём, пока Docker поднимется (до 3 минут)..." -ForegroundColor Cyan
  $deadline = (Get-Date).AddMinutes(3)
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 5
    docker version 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) {
      Write-Host "Docker готов." -ForegroundColor Green
      docker version --format '  server {{.Server.Version}}'
      docker compose version | Select-Object -First 1
      break
    }
  }
} else {
  Write-Warning "Docker Desktop не найден по стандартному пути. Установи вручную и запусти снова."
}

Write-Host ""
Write-Host "Дальше: scripts\start.ps1" -ForegroundColor Yellow