# Issue a fresh recovery code for a username (admin action, for people who lost theirs).
# Usage: powershell -File scripts\recovery-code.ps1 -Username "anya"

param(
  [Parameter(Mandatory = $true)][string]$Username
)

$ErrorActionPreference = "Stop"
$serverDir = Join-Path (Split-Path -Parent $PSScriptRoot) "server"
Set-Location $serverDir

$usernameClean = $Username.Trim().ToLower()
$email = "$usernameClean@femboyclub.local"

# 12 chars from the same unambiguous alphabet the server uses
$alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".ToCharArray()
$raw = -join (1..12 | ForEach-Object { $alphabet[(Get-Random -Maximum $alphabet.Length)] })
$code = ($raw -replace '(.{4})(.{4})(.{4})', '$1-$2-$3')

# SHA-256 of the code without dashes, uppercase, lowercase hex (same as backend)
$sha = [System.Security.Cryptography.SHA256]::Create()
try {
  $hashBytes = $sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($raw.ToUpper()))
} finally { $sha.Dispose() }
$hashHex = ($hashBytes | ForEach-Object { $_.ToString("x2") }) -join ""

$js = "db.accounts.updateOne({email_normalised:'$email'},{`$set:{recovery_code:'$hashHex'}})"
$result = docker compose exec -T database mongosh revolt --quiet --eval $js
Write-Host $result

if ($result -match "modifiedCount: 0") {
  Write-Warning "Аккаунт '$usernameClean' не найден или код не изменился."
  exit 1
}

Write-Host ""
Write-Host "Новый код восстановления для '$usernameClean':" -ForegroundColor Cyan
Write-Host "  $code" -ForegroundColor Green
Write-Host ""
Write-Host "Передай его пользователю лично. На странице входа -> «Забыл пароль»." -ForegroundColor DarkGray