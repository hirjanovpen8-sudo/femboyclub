# Generates FemboyClub runtime config for the Stoat self-hosted stack.
# Idempotent: existing secrets in Revolt.toml are preserved and re-used.
# Run from anywhere:   powershell -File scripts\generate-config.ps1

param(
  [string]$Domain = "femboyclub.91-216-46-204.sslip.io",
  [string]$ServerDir = "D:\FemboyClub\server",
  [switch]$Force
)

$ErrorActionPreference = "Stop"

$tomlPath    = Join-Path $ServerDir "Revolt.toml"
$template    = Join-Path $ServerDir "femboyclub.toml"
$secretsPath = Join-Path $ServerDir "secrets.env"
$envWebPath  = Join-Path $ServerDir ".env.web"
$envPath     = Join-Path $ServerDir ".env"
$stoatJson   = Join-Path $ServerDir "stoat.json"
$livekitPath = Join-Path $ServerDir "livekit.yml"

if (-not (Test-Path $template)) { throw "missing template: $template" }

# ---------- helpers ----------
function Write-Text([string]$path, [string]$text) {
  [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
}

function New-RandomBytes([int]$n) {
  $b = New-Object byte[] $n
  $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
  try { $rng.GetBytes($b) } finally { $rng.Dispose() }
  return $b
}

function New-Base64Key {
  [Convert]::ToBase64String((New-RandomBytes 32))
}

function New-Hex([int]$bytes) {
  $b = New-RandomBytes $bytes
  ($b | ForEach-Object { $_.ToString("x2") }) -join ""
}

function Base64Url([byte[]]$bytes) {
  $s = [Convert]::ToBase64String($bytes)
  $s.Replace("+", "-").Replace("/", "_").TrimEnd("=")
}

function Find-OpenSSL {
  foreach ($p in @(
      "C:\Program Files\Git\usr\bin\openssl.exe",
      "C:\Program Files\Git\mingw64\bin\openssl.exe")) {
    if (Test-Path $p) { return $p }
  }
  $cmd = Get-Command openssl -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

function New-VapidKeys {
  $openssl = Find-OpenSSL
  if (-not $openssl) { return $null }

  $tmpPem = Join-Path $env:TEMP ("vapid-" + [guid]::NewGuid().ToString("N") + ".pem")
  $tmpDer = Join-Path $env:TEMP ("vapid-" + [guid]::NewGuid().ToString("N") + ".der")
  $outLog = Join-Path $env:TEMP ("vapid-out-" + [guid]::NewGuid().ToString("N") + ".log")
  $errLog = Join-Path $env:TEMP ("vapid-err-" + [guid]::NewGuid().ToString("N") + ".log")
  try {
    $p1 = Start-Process -FilePath $openssl -ArgumentList @("ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", $tmpPem) `
      -Wait -PassThru -NoNewWindow -RedirectStandardOutput $outLog -RedirectStandardError $errLog
    if ($p1.ExitCode -ne 0 -or -not (Test-Path $tmpPem)) { throw "openssl ecparam failed: $(Get-Content $errLog -Raw -ErrorAction SilentlyContinue)" }

    $pemText = Get-Content -Raw -LiteralPath $tmpPem
    $priv = Base64Url ([System.Text.Encoding]::ASCII.GetBytes($pemText))

    $p2 = Start-Process -FilePath $openssl -ArgumentList @("ec", "-in", $tmpPem, "-outform", "DER", "-out", $tmpDer) `
      -Wait -PassThru -NoNewWindow -RedirectStandardOutput $outLog -RedirectStandardError $errLog
    if ($p2.ExitCode -ne 0 -or -not (Test-Path $tmpDer)) { throw "openssl ec failed: $(Get-Content $errLog -Raw -ErrorAction SilentlyContinue)" }

    $der = [System.IO.File]::ReadAllBytes($tmpDer)
    $pubBytes = $der[($der.Length - 65)..($der.Length - 1)]
    $pub = Base64Url $pubBytes

    return @{ Private = $priv; Public = $pub }
  } finally {
    Remove-Item $tmpPem, $tmpDer, $outLog, $errLog -ErrorAction SilentlyContinue
  }
}

# ---------- preserve or generate secrets ----------
$existing = @{}
if ((Test-Path $tomlPath) -and -not $Force) {
  foreach ($line in Get-Content -LiteralPath $tomlPath) {
    if ($line -match '^\s*encryption_key\s*=\s*"([^"]+)"')   { $existing.FilesKey = $Matches[1] }
    if ($line -match '^\s*private_key\s*=\s*"([^"]+)"')      { $existing.VapidPriv = $Matches[1] }
    if ($line -match '^\s*public_key\s*=\s*"([^"]+)"')       { $existing.VapidPub = $Matches[1] }
  }
  # livekit key/secret live under [api.livekit.nodes.worldwide]
  $lk = Get-Content -LiteralPath $tomlPath | Select-String -Pattern '^\s*(key|secret)\s*=\s*"([^"]+)"' -Context 0,0
  $inWorldwide = $false
  foreach ($l in Get-Content -LiteralPath $tomlPath) {
    if ($l -match '^\[api\.livekit\.nodes\.worldwide\]') { $inWorldwide = $true; continue }
    if ($inWorldwide -and $l -match '^\s*key\s*=\s*"([^"]+)"')    { $existing.LivekitKey = $Matches[1] }
    if ($inWorldwide -and $l -match '^\s*secret\s*=\s*"([^"]+)"') { $existing.LivekitSecret = $Matches[1] }
    if ($inWorldwide -and $l -match '^\[') { break }
  }
}

$reused = $false
if ($existing.Count -gt 0 -and -not $Force) {
  Write-Host "Re-using existing secrets from Revolt.toml" -ForegroundColor Green
  $filesKey = $existing.FilesKey
  $livekitKey = $existing.LivekitKey
  $livekitSecret = $existing.LivekitSecret
  if ($existing.VapidPriv -and $existing.VapidPub) {
    $vapidPriv = $existing.VapidPriv
    $vapidPub = $existing.VapidPub
  } else { $reused = $false }
} else {
  Write-Host "Generating new secrets..." -ForegroundColor Yellow
  $filesKey = New-Base64Key
  $livekitKey = New-Hex 6
  $livekitSecret = New-Hex 24
}

if (-not $vapidPriv) {
  $v = New-VapidKeys
  if ($v) {
    $vapidPriv = $v.Private
    $vapidPub = $v.Public
  } else {
    Write-Warning "openssl not found: falling back to example VAPID keys. Web push will not work (in-app notifications still do)."
    $vapidPriv = "LS0tLS1CRUdJTiBFQyBQUklWQVRFIEtFWS0tLS0tCk1IY0NBUUVFSUJSUWpyTWxLRnBiVWhsUHpUbERvcEliYk1yeVNrNXpKYzVYVzIxSjJDS3hvQW9HQ0NxR1NNNDkKQXdFSG9VUURRZ0FFWnkrQkg2TGJQZ2hEa3pEempXOG0rUXVPM3pCajRXT1phdkR6ZU00c0pqbmFwd1psTFE0WAp1ZDh2TzVodU94QWhMQlU3WWRldVovWHlBdFpWZmNyQi9BPT0KLS0tLS1FTkQgRUMgUFJJVkFURSBLRVktLS0tLQo"
    $vapidPub = "BGcvgR-i2z4IQ5Mw841vJvkLjt8wY-FjmWrw83jOLCY52qcGZS0OF7nfLzuYbjsQISwVO2HXrmf18gLWVX3Kwfw="
  }
}

# ---------- render Revolt.toml ----------
$toml = Get-Content -Raw -LiteralPath $template
$toml = $toml.Replace("__DOMAIN__", $Domain)
$toml = $toml.Replace("__FILES_ENC_KEY__", $filesKey)
$toml = $toml.Replace("__VAPID_PRIV__", $vapidPriv)
$toml = $toml.Replace("__VAPID_PUB__", $vapidPub)
$toml = $toml.Replace("__LIVEKIT_KEY__", $livekitKey)
$toml = $toml.Replace("__LIVEKIT_SECRET__", $livekitSecret)
Write-Text $tomlPath $toml
Write-Host "Wrote $tomlPath"

# ---------- env files ----------
$secrets = @"
# Generated by scripts/generate-config.ps1 - keep this file out of git.
REVOLT__PUSHD__VAPID__PRIVATE_KEY='$vapidPriv'
REVOLT__PUSHD__VAPID__PUBLIC_KEY='$vapidPub'
REVOLT__FILES__ENCRYPTION_KEY='$filesKey'
REVOLT__API__LIVEKIT__NODES__WORLDWIDE__KEY='$livekitKey'
REVOLT__API__LIVEKIT__NODES__WORLDWIDE__SECRET='$livekitSecret'
"@
Write-Text $secretsPath $secrets

Write-Text $envPath "STOAT_DOMAIN=$Domain"

$envWeb = @"
HOSTNAME=https://$Domain
VITE_HOST=$Domain
VITE_API_URL=https://$Domain/api
VITE_DEV_GIFBOX_URL=https://$Domain/gifbox
VITE_GIFBOX_API_KEY=
"@
Write-Text $envWebPath $envWeb

$json = '{ "api": "https://' + $Domain + '/api" }'
Write-Text $stoatJson $json

# ---------- livekit ----------
$livekit = @"
rtc:
  use_external_ip: true
  port_range_start: 50000
  port_range_end: 50100
  tcp_port: 7881

redis:
  address: redis:6379

turn:
  enabled: false

keys:
  ${livekitKey}: ${livekitSecret}

webhook:
  api_key: $livekitKey
  urls:
    - "http://voice-ingress:8500/worldwide"
"@
Write-Text $livekitPath $livekit
Write-Host "Wrote livekit.yml, .env, .env.web, stoat.json, secrets.env"
Write-Host ""
Write-Host "Domain: https://$Domain" -ForegroundColor Cyan