# Build FemboyClub icons from SVG using headless Chrome (no external deps).
# Inlines the SVG into the page so no file:// fetching is involved.

param(
  [string]$Root = "D:\FemboyClub",
  [string]$OutDir = "D:\FemboyClub\branding\out"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$chromeCandidates = @(
  "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
  "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
  "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
$chrome = $chromeCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $chrome) { throw "Chrome/Edge not found" }

$brandDir = Join-Path $Root "branding"
$logoSvg = Get-Content -Raw -LiteralPath (Join-Path $brandDir "logo.svg")
$wordSvg = Get-Content -Raw -LiteralPath (Join-Path $brandDir "wordmark.svg")

$tmp = Join-Path $env:TEMP "fc-brand"
New-Item -ItemType Directory -Force -Path $OutDir, $tmp | Out-Null

function Render-Inline {
  param([string]$Svg, [int]$Size, [string]$Png, [string]$BodyStyle = "", [switch]$Opaque)

  $html = @"
<!doctype html><html><head><meta charset="utf-8">
<style>
  html,body{margin:0;padding:0;width:100%;height:100%;overflow:hidden;background:transparent}
  body{display:grid;place-items:center}
  svg{width:100%;height:100%;display:block}
  $BodyStyle
</style></head><body>$Svg</body></html>
"@

  $htmlPath = Join-Path $tmp ("page-" + [guid]::NewGuid().ToString("N") + ".html")
  Set-Content -LiteralPath $htmlPath -Value $html -Encoding UTF8
  $uri = ([uri]$htmlPath).AbsoluteUri
  $profile = Join-Path $tmp ("prof-" + [guid]::NewGuid().ToString("N"))
  $args = @(
    "--headless=new", "--disable-gpu", "--hide-scrollbars", "--no-first-run",
    "--force-device-scale-factor=1", "--user-data-dir=$profile",
    "--window-size=$Size,$Size", "--screenshot=$Png",
    "--virtual-time-budget=1500"
  )
  if (-not $Opaque) { $args += "--default-background-color=00000000" }
  $args += $uri
  $p = Start-Process -FilePath $chrome -ArgumentList $args -Wait -PassThru -NoNewWindow
  if (-not (Test-Path $Png) -or (Get-Item $Png).Length -eq 0) { throw "render failed ($($p.ExitCode)): $Png" }
}

# 1. logo renders
foreach ($size in 192, 512) {
  Render-Inline -Svg $logoSvg -Size $size -Png (Join-Path $OutDir "logo-$size.png")
}

# 2. maskable 512: solid gradient square, badge inside safe zone
Render-Inline -Svg $logoSvg -Size 512 -Png (Join-Path $OutDir "maskable-512.png") -Opaque `
  -BodyStyle "body{background:#0b0612;padding:22%} svg{width:100%;height:100%}"

# 3. favicon sizes for ICO
$icoPngs = @()
foreach ($size in 16, 24, 32, 48, 64, 128, 256) {
  $png = Join-Path $tmp "ico-$size.png"
  Render-Inline -Svg $logoSvg -Size $size -Png $png
  $icoPngs += , @($size, $png)
}

# 4. monochrome mask icon
$mono = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512"><path fill="#fff" d="M186 150 h150 a22 22 0 0 1 0 44 h-106 v58 h84 a22 22 0 0 1 0 44 h-84 v104 a26 26 0 0 1 -52 0 v-226 a26 26 0 0 1 26 -26 z"/></svg>'
Set-Content -LiteralPath (Join-Path $OutDir "monochrome.svg") -Value $mono -Encoding UTF8
Set-Content -LiteralPath (Join-Path $OutDir "wordmark.svg") -Value $wordSvg -Encoding UTF8

# 5. wordmark preview (wide)
Render-Inline -Svg $wordSvg -Size 720 -Png (Join-Path $OutDir "wordmark.png") -Opaque `
  -BodyStyle "body{background:#0b0612;padding:6% 8%} svg{width:100%;height:auto}"

# 6. pack ICO (PNG payloads are valid inside ICO)
function New-Ico {
  param([array]$Entries, [string]$Path)
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]$Entries.Count)
  $offset = 6 + 16 * $Entries.Count
  $payloads = @()
  foreach ($e in $Entries) {
    $bytes = [System.IO.File]::ReadAllBytes($e[1])
    $payloads += , $bytes
    $dim = if ($e[0] -ge 256) { 0 } else { $e[0] }
    $bw.Write([byte]$dim); $bw.Write([byte]$dim); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([uint16]1); $bw.Write([uint16]32); $bw.Write([uint32]$bytes.Length); $bw.Write([uint32]$offset)
    $offset += $bytes.Length
  }
  foreach ($p in $payloads) { $bw.Write($p) }
  $bw.Flush()
  [System.IO.File]::WriteAllBytes($Path, $ms.ToArray())
  $bw.Dispose(); $ms.Dispose()
}
New-Ico -Entries $icoPngs -Path (Join-Path $OutDir "icon.ico")

# 7. copy into for-web whitelabel fallback assets
$dst = Join-Path $Root "web\packages\client\scripts\assets_fallback\web"
if (Test-Path $dst) {
  Copy-Item (Join-Path $OutDir "logo-192.png")     (Join-Path $dst "android-chrome-192x192.png") -Force
  Copy-Item (Join-Path $OutDir "logo-512.png")     (Join-Path $dst "android-chrome-512x512.png") -Force
  Copy-Item (Join-Path $OutDir "maskable-512.png") (Join-Path $dst "masking-512x512.png") -Force
  Copy-Item (Join-Path $OutDir "monochrome.svg")   (Join-Path $dst "monochrome.svg") -Force
  Copy-Item (Join-Path $OutDir "icon.ico")         (Join-Path $dst "icon.ico") -Force
  Copy-Item (Join-Path $OutDir "wordmark.svg")     (Join-Path $dst "wordmark.svg") -Force
  "copied -> $dst"
}

Get-ChildItem $OutDir -File | Select-Object Name, Length | Format-Table -AutoSize | Out-String