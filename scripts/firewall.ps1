# Open the required inbound ports in Windows Firewall.
# Run as Administrator on the machine that runs the stack.

$ErrorActionPreference = "Stop"

$p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
  Write-Host "Run as Administrator." -ForegroundColor Red
  exit 1
}

$rules = @(
  @{ Name = "FemboyClub HTTP";    Proto = "TCP"; Ports = "80" },
  @{ Name = "FemboyClub HTTPS";   Proto = "TCP"; Ports = "443" },
  @{ Name = "FemboyClub LiveKit"; Proto = "TCP"; Ports = "7881" },
  @{ Name = "FemboyClub Voice";   Proto = "UDP"; Ports = "50000-50100" }
)

foreach ($r in $rules) {
  Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue | Remove-NetFirewallRule -ErrorAction SilentlyContinue
  New-NetFirewallRule -DisplayName $r.Name -Direction Inbound -Protocol $r.Proto -LocalPort $r.Ports -Action Allow | Out-Null
  Write-Host ("OK  {0}  {1} {2}" -f $r.Name, $r.Proto, $r.Ports) -ForegroundColor Green
}

Write-Host ""
Write-Host "Теперь пробрось те же порты на роутере (docs\PORTS_XIAOMI.md)." -ForegroundColor Yellow