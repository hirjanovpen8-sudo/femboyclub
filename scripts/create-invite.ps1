# Create an invite code for FemboyClub (registration is invite-only).
# Usage: powershell -File scripts\create-invite.ps1 [-Code "mycode"]
#        powershell -File scripts\create-invite.ps1 -Count 5

param(
  [string]$Code,
  [int]$Count = 1,
  [string]$Domain = "femboyclub.91-216-46-204.sslip.io"
)

$ErrorActionPreference = "Stop"
$serverDir = Join-Path (Split-Path -Parent $PSScriptRoot) "server"
Set-Location $serverDir

function New-Code {
  $alphabet = "abcdefghjkmnpqrstuvwxyz23456789"
  -join (1..8 | ForEach-Object { $alphabet[(Get-Random -Maximum $alphabet.Length)] })
}

for ($i = 0; $i -lt $Count; $i++) {
  $c = if ($Code -and $Count -eq 1) { $Code } else { New-Code }
  $js = "db.account_invites.insertOne({_id:'$c'})"
  docker compose exec -T database mongosh revolt --quiet --eval $js | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "mongosh failed" }
  Write-Host ("Инвайт: {0}" -f $c) -ForegroundColor Green
  Write-Host ("Ссылка: https://{0}/invite/{1}" -f $Domain, $c) -ForegroundColor Cyan
}

Write-Host ""
Write-Host "Регистрация: https://$Domain -> 'Создать аккаунт' -> ввести код." -ForegroundColor DarkGray