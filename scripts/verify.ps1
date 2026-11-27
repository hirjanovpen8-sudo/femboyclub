# Проверка запущенного FemboyClub: контейнеры, HTTPS, API, сертификат.
# Запускать после scripts\start.ps1.
param(
  [string]$Domain = "femboyclub.91-216-46-204.sslip.io",
  [string]$ServerDir = "D:\FemboyClub\server"
)

$ErrorActionPreference = "Continue"
Set-Location $ServerDir
$ok = 0; $fail = 0
function Check([string]$name, [scriptblock]$test) {
  try {
    $r = & $test
    if ($r) { Write-Host ("  OK   {0}" -f $name) -ForegroundColor Green; $script:ok++ }
    else { Write-Host ("  FAIL {0}" -f $name) -ForegroundColor Red; $script:fail++ }
  } catch {
    Write-Host ("  FAIL {0}: {1}" -f $name, $_.Exception.Message) -ForegroundColor Red
    $script:fail++
  }
}

Write-Host "1. Контейнеры" -ForegroundColor Cyan
$ps = docker compose ps --format json 2>$null | Out-String
$running = ([regex]::Matches($ps, '"State":"running"')).Count
"  запущено: $running"
Check "api/events/web/caddy подняты" { $running -ge 8 }
Check "quota-сервис в списке" { $ps -match 'quota' }

Write-Host "2. Локальный HTTP" -ForegroundColor Cyan
Check "Caddy отвечает на 127.0.0.1" {
  try { (Invoke-WebRequest -Uri "http://127.0.0.1" -MaximumRedirection 0 -UseBasicParsing -TimeoutSec 5).StatusCode -in 301,308 }
  catch { $_.Exception.Response.StatusCode.value__ -in 301,308 }
}

Write-Host "3. Discovery для клиента" -ForegroundColor Cyan
Check "/.well-known/stoat отдаёт api" {
  $r = Invoke-RestMethod -Uri "https://$Domain/.well-known/stoat" -TimeoutSec 10
  $r.api -match '/api'
}

Write-Host "4. API" -ForegroundColor Cyan
Check "/api/ping или /api отвечает" {
  $r = Invoke-WebRequest -Uri "https://$Domain/api" -UseBasicParsing -TimeoutSec 10
  $r.StatusCode -in 200,204,404,405
}

Write-Host "5. Сертификат" -ForegroundColor Cyan
$openssl = "C:\Program Files\Git\usr\bin\openssl.exe"
if (Test-Path $openssl) {
  $out = & $openssl s_client -connect "${Domain}:443" -servername $Domain 2>&1 | Out-String
  Check "TLS-сертификат валиден (verify return code 0)" { $out -match "Verify return code: 0" }
  $issuer = ($out -split "`n" | Select-String 'issuer=' | Select-Object -First 1).Line
  "  $issuer"
} else { Write-Host "  openssl не найден, пропускаем" -ForegroundColor Yellow }

Write-Host "6. DNS" -ForegroundColor Cyan
Check "домен резолвится в публичный IP" {
  $dns = Resolve-DnsName $Domain -Type A -ErrorAction Stop
  $dns.IPAddress -contains "91.216.46.204"
}

Write-Host ""
if ($fail -eq 0) {
  Write-Host "ВСЁ ОК ($ok проверок). Создай инвайт: scripts\create-invite.ps1" -ForegroundColor Green
} else {
  Write-Host "Проблем: $fail, успешно: $ok" -ForegroundColor Yellow
  Write-Host "Смотри логи: docker compose logs --tail 100 caddy api" -ForegroundColor DarkGray
}
exit $fail