# Ежедневная задача для бэкапов (Планировщик Windows).
# Запускать от администратора. Удалить: Unregister-ScheduledTask -TaskName FemboyClubBackup

param(
  [string]$Time = "04:00",
  [string]$Script = "D:\FemboyClub\scripts\backup.ps1"
)

$ErrorActionPreference = "Stop"

$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host "Run as Administrator." -ForegroundColor Red
  exit 1
}

if (-not (Test-Path $Script)) { throw "backup script not found: $Script" }

$action = New-ScheduledTaskAction -Execute "powershell.exe" `
  -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$Script`""

$trigger = New-ScheduledTaskTrigger -Daily -At $Time

$settings = New-ScheduledTaskSettingsSet `
  -StartWhenAvailable `
  -DontStopIfGoingOnBatteries `
  -AllowStartIfOnBatteries `
  -ExecutionTimeLimit (New-TimeSpan -Hours 2)

Register-ScheduledTask -TaskName "FemboyClubBackup" -Action $action -Trigger $trigger `
  -Settings $settings -RunLevel Highest -User "SYSTEM" -Force | Out-Null

Write-Host "Задача создана: FemboyClubBackup, ежедневно в $Time" -ForegroundColor Green
Write-Host "Проверить: Get-ScheduledTask FemboyClubBackup | Select State, @{n='Next';e={$_.NextRunTime}}"
Write-Host "Запустить сейчас: Start-ScheduledTask FemboyClubBackup" -ForegroundColor DarkGray