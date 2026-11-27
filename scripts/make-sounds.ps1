# Generate pleasant UI sounds for FemboyClub with ffmpeg.
# Soft sines, short fades, a touch of echo: no harsh clicks.

param(
  [string]$Root = "D:\FemboyClub"
)

$ErrorActionPreference = "Stop"
$ff = (Get-Command ffmpeg -ErrorAction SilentlyContinue).Source
if (-not $ff) { throw "ffmpeg not found in PATH" }

$outDir = Join-Path $Root "branding\sounds"
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

function New-Tones {
  param(
    [array]$Notes,          # @( @(freq, durSeconds), ... )
    [string]$Out,
    [double]$Volume = 0.55,
    [switch]$Mix,
    [double]$Echo = 0.2
  )

  # A single flat note gets unrolled by PowerShell: @(740, 0.055) -> two scalars.
  # Normalise it back to a list of note pairs.
  if ($Notes.Count -eq 2 -and -not ($Notes[0] -is [array])) {
    $Notes = ,@([double]$Notes[0], [double]$Notes[1])
  }

  if ($Notes.Count -eq 1) {
    $f0 = [double]$Notes[0][0]
    $d0 = [double]$Notes[0][1]
    $in = @("-f", "lavfi", "-i", "sine=frequency=$f0`:duration=$d0")
    $fadeOut = [math]::Max(0.0, $d0 - 0.05)
    $chain = "[0:a]afade=t=in:st=0:d=0.005,afade=t=out:st=$fadeOut`:d=0.05,volume=$Volume,aecho=0.8:0.6:55:$Echo[out]"
  } else {
    $in = @()
    $fc = @()
    $lbl = @()
    for ($i = 0; $i -lt $Notes.Count; $i++) {
      $f = [double]$Notes[$i][0]
      $d = [double]$Notes[$i][1]
      $in += @("-f", "lavfi", "-i", "sine=frequency=$f`:duration=$d")
      $fadeOut = [math]::Max(0.0, $d - 0.06)
      $fc += "[$i`:a]afade=t=in:st=0:d=0.01,afade=t=out:st=$fadeOut`:d=0.06[a$i]"
      $lbl += "[a$i]"
    }
    $join = if ($Mix) { "amix=inputs=$($Notes.Count):normalize=1" } else { "concat=n=$($Notes.Count):v=0:a=1" }
    $chain = ($fc -join ";") + ";" + ($lbl -join "") + "$join,volume=$Volume,aecho=0.8:0.6:55:$Echo[out]"
  }

  & $ff -nostdin -y -hide_banner -loglevel error @in -filter_complex $chain -map "[out]" -c:a libvorbis -q:a 5 $Out
  if ($LASTEXITCODE -ne 0) { throw "ffmpeg failed: $Out" }
}

# --- messages & notifications ---------------------------------------------
New-Tones -Notes @(@(1046, 0.11), @(1318, 0.17)) -Out (Join-Path $outDir "message_sound.ogg") -Volume 0.45 -Echo 0.16

# --- voice channel join / leave -------------------------------------------
New-Tones -Notes @(@(523, 0.10), @(659, 0.11), @(784, 0.14)) -Out (Join-Path $outDir "user_join_voice.ogg") -Volume 0.45
New-Tones -Notes @(@(784, 0.10), @(659, 0.11), @(523, 0.14)) -Out (Join-Path $outDir "user_leave_voice.ogg") -Volume 0.45
New-Tones -Notes @(@(659, 0.06), @(784, 0.06), @(1046, 0.09)) -Out (Join-Path $outDir "user_moved.ogg") -Volume 0.4 -Echo 0.12

# --- mute / deafen ---------------------------------------------------------
New-Tones -Notes @(@(740, 0.055)) -Out (Join-Path $outDir "mute.ogg") -Volume 0.3 -Echo 0.1
New-Tones -Notes @(@(988, 0.06)) -Out (Join-Path $outDir "unmute.ogg") -Volume 0.3 -Echo 0.1
New-Tones -Notes @(@(587, 0.07)) -Out (Join-Path $outDir "deafen.ogg") -Volume 0.3 -Echo 0.1
New-Tones -Notes @(@(880, 0.07)) -Out (Join-Path $outDir "undeafen.ogg") -Volume 0.3 -Echo 0.1

# --- screenshare -----------------------------------------------------------
New-Tones -Notes @(@(440, 0.28), @(554, 0.28), @(659, 0.30)) -Out (Join-Path $outDir "stream_start.ogg") -Volume 0.35 -Mix -Echo 0.22
New-Tones -Notes @(@(659, 0.26), @(554, 0.26), @(440, 0.28)) -Out (Join-Path $outDir "stream_end.ogg") -Volume 0.35 -Mix -Echo 0.22
New-Tones -Notes @(@(880, 0.07), @(1046, 0.09)) -Out (Join-Path $outDir "stream_viewer_join.ogg") -Volume 0.32 -Echo 0.12
New-Tones -Notes @(@(1046, 0.07), @(880, 0.09)) -Out (Join-Path $outDir "stream_viewer_leave.ogg") -Volume 0.32 -Echo 0.12

# --- ringtones -------------------------------------------------------------
New-Tones -Notes @(@(784, 0.16), @(988, 0.16), @(1175, 0.22), @(988, 0.16), @(784, 0.16), @(659, 0.26)) `
  -Out (Join-Path $outDir "ringtone_incoming.ogg") -Volume 0.3 -Echo 0.25
New-Tones -Notes @(@(587, 0.18), @(698, 0.18), @(880, 0.30)) `
  -Out (Join-Path $outDir "ringtone_outgoing.ogg") -Volume 0.28 -Echo 0.25

# --- copy into web fallback assets and server assets ----------------------
$targets = @(
  (Join-Path $Root "web\packages\client\scripts\assets_fallback\sounds"),
  (Join-Path $Root "server\assets\sounds")
)
foreach ($t in $targets) {
  if (Test-Path (Split-Path $t -Parent)) {
    New-Item -ItemType Directory -Force -Path $t | Out-Null
    Copy-Item (Join-Path $outDir "*.ogg") $t -Force
    Write-Host "copied -> $t"
  }
}

Get-ChildItem $outDir -Filter *.ogg | Select-Object Name, Length | Sort-Object Name | Format-Table -AutoSize | Out-String