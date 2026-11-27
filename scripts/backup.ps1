# Backup FemboyClub: MongoDB dump + MinIO attachments copy.
# Usage: powershell -File scripts\backup.ps1 [-KeepDays 14]

param([int]$KeepDays = 14)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$serverDir = Join-Path $root "server"
$backupRoot = Join-Path $root "backups"
$stamp = Get-Date -Format "yyyy-MM-dd_HHmm"
$target = Join-Path $backupRoot $stamp
New-Item -ItemType Directory -Force -Path $target | Out-Null

Set-Location $serverDir

Write-Host "1/2 MongoDB dump..." -ForegroundColor Cyan
$dump = Join-Path $target "mongo.archive.gz"
cmd /c "docker compose exec -T database mongodump --uri mongodb://database/revolt --archive --gzip > `"$dump`""
if ($LASTEXITCODE -ne 0) { throw "mongodump failed" }

Write-Host "2/2 MinIO attachments..." -ForegroundColor Cyan
$minioSrc = Join-Path $serverDir "data\minio"
if (Test-Path $minioSrc) {
  robocopy $minioSrc (Join-Path $target "minio") /E /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" }
}

# retention
Get-ChildItem $backupRoot -Directory | Where-Object {
  $_.Name -match '^\d{4}-\d{2}-\d{2}_\d{4}$' -and (Get-Date $_.Name.Replace('_', ' ')) -lt (Get-Date).AddDays(-$KeepDays)
} | ForEach-Object {
  Write-Host "Удаляю старый бэкап $($_.Name)" -ForegroundColor DarkGray
  Remove-Item $_.FullName -Recurse -Force
}

$size = [math]::Round((Get-ChildItem $target -Recurse -File | Measure-Object Length -Sum).Sum / 1MB, 1)
Write-Host "Готово: $target ($size МБ)" -ForegroundColor Green