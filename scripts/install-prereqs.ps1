# Install prerequisites for FemboyClub: WSL2 + Virtual Machine Platform.
# Requires administrator rights. A reboot is REQUIRED after this script.

$ErrorActionPreference = "Stop"

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host "Run this script as Administrator." -ForegroundColor Red
  exit 1
}

Write-Host "Enabling Windows features (no restart yet)..." -ForegroundColor Cyan
$features = @("Microsoft-Windows-Subsystem-Linux", "VirtualMachinePlatform")
foreach ($f in $features) {
  $state = (Get-WindowsOptionalFeature -Online -FeatureName $f).State
  Write-Host ("  {0}: {1}" -f $f, $state)
  if ($state -ne "Enabled") {
    $r = dism.exe /online /enable-feature /featurename:$f /all /norestart 2>&1
    if ($LASTEXITCODE -ne 0) { Write-Warning "dism failed for $f`: $r" }
  }
}

# WSL kernel / default version (may need the reboot to take effect)
try {
  wsl --set-default-version 2 2>&1 | Out-Null
  Write-Host "WSL default version set to 2."
} catch {
  Write-Warning "wsl --set-default-version failed (expected before reboot)."
}

Write-Host ""
Write-Host "==================================================" -ForegroundColor Yellow
Write-Host " Готово. НУЖНА ПЕРЕЗАГРУЗКА." -ForegroundColor Yellow
Write-Host " После ребута запусти: scripts\install-docker.ps1" -ForegroundColor Yellow
Write-Host "==================================================" -ForegroundColor Yellow