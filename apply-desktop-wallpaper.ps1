
param(
  [string]$Scene = "",
  [string]$FilePath = "",
  [switch]$List,
  [switch]$NoClock,
  [int]$CharScale = 10,
  [double]$Speed = 1.0,
  [int]$Crt = 55
)

$ErrorActionPreference = 'Stop'
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$AsciiHtml = Join-Path $RootDir 'ascii.html'

function Get-ScenesFromHtml {
  param([string]$HtmlPath)
  $raw = Get-Content -LiteralPath $HtmlPath -Raw -Encoding UTF8
  $sStart = $raw.IndexOf('/* WALLPAPER_ENGINE_SCENES_START */')
  $sEnd = $raw.IndexOf('/* WALLPAPER_ENGINE_SCENES_END */')
  if ($sStart -lt 0 -or $sEnd -lt 0) { throw "Could not find scene engine markers in $HtmlPath" }
  $block = $raw.Substring($sStart, $sEnd - $sStart)
  $matches = [regex]::Matches($block, "\{\s*id:\s*'([^']+)',\s*name:\s*'([^']+)',\s*cat:\s*'([^']+)',\s*desc:\s*'([^']*)'")
  $list = @()
  foreach ($m in $matches) {
    $list += [pscustomobject]@{
      Id   = $m.Groups[1].Value
      Name = $m.Groups[2].Value
      Cat  = $m.Groups[3].Value
      Desc = $m.Groups[4].Value
    }
  }
  return $list
}

function Build-StandaloneWallpaper {
  param(
    [string]$HtmlPath,
    [string]$SceneId,
    [string]$OutHtmlPath,
    [bool]$ShowClock,
    [int]$Scale,
    [double]$AnimSpeed,
    [int]$CrtPct
  )
  $raw = Get-Content -LiteralPath $HtmlPath -Raw -Encoding UTF8
  $mStart = $raw.IndexOf('/* WALLPAPER_ENGINE_MATH_START */')
  $mEnd = $raw.IndexOf('/* WALLPAPER_ENGINE_MATH_END */')
  $sStart = $raw.IndexOf('/* WALLPAPER_ENGINE_SCENES_START */')
  $sEnd = $raw.IndexOf('/* WALLPAPER_ENGINE_SCENES_END */')
  if ($mStart -lt 0 -or $mEnd -lt 0 -or $sStart -lt 0 -or $sEnd -lt 0) {
    throw "Could not extract wallpaper engine from $HtmlPath"
  }
  $mathCode = $raw.Substring($mStart, $mEnd - $mStart)
  $scenesCode = $raw.Substring($sStart, $sEnd - $sStart)
  $crtOpacity = [Math]::Round($CrtPct / 100.0, 2).ToString([System.Globalization.CultureInfo]::InvariantCulture)
  $speedStr = $AnimSpeed.ToString([System.Globalization.CultureInfo]::InvariantCulture)
  $clockDisplay = if ($ShowClock) { 'block' } else { 'none' }

  $template = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>ASCII.REST Animated Desktop Wallpaper</title>
<style>
  html, body { margin: 0; padding: 0; width: 100%; height: 100%; overflow: hidden; background: #030406; }
  canvas { display: block; width: 100vw; height: 100vh; }
  .crt {
    position: fixed; inset: 0; pointer-events: none; opacity: __CRT_OPACITY__;
    background: repeating-linear-gradient(to bottom, rgba(255,255,255,0) 0px, rgba(255,255,255,0) 2px, rgba(0,0,0,0.28) 3px, rgba(0,0,0,0.28) 4px);
  }
  .clock {
    position: fixed; top: 24px; right: 28px; padding: 12px 16px; border-radius: 10px;
    background: rgba(7, 10, 15, 0.58); backdrop-filter: blur(8px);
    border: 1px solid rgba(255,255,255,0.14); color: #e2e8f0;
    font-family: ui-monospace, "Cascadia Code", Consolas, monospace; text-align: right;
    display: __CLOCK_DISPLAY__; pointer-events: none;
  }
  .clock .t { font-size: 28px; font-weight: 800; color: #5ef2b8; line-height: 1.05; }
  .clock .d { font-size: 11px; opacity: 0.78; margin-top: 4px; }
</style>
</head>
<body>
<canvas id="c"></canvas>
<div class="crt"></div>
<div class="clock"><div class="t" id="ct">00:00:00</div><div class="d" id="cd"></div></div>
<script>
(() => {
  const canvas = document.getElementById('c');
  const ctx = canvas.getContext('2d', { alpha: false });
  const sceneCharSize = __CHAR_SCALE__;
  const sceneSpeed = __ANIM_SPEED__;
  let activeSceneId = '__SCENE_ID__';
  let cols = 120, rows = 50, charW = sceneCharSize * 0.6, charH = sceneCharSize;
  let charBuf = [], colBuf = [];

  __MATH_CODE__

  function setCell(x, y, ch, color) {
    x = x | 0; y = y | 0;
    if (x < 0 || x >= cols || y < 0 || y >= rows) return;
    const idx = y * cols + x;
    charBuf[idx] = ch;
    colBuf[idx] = Array.isArray(color) ? rgb(color[0], color[1], color[2]) : color;
  }
  function clearGrid(bgChar = ' ', bgColor = '#111') { charBuf.fill(bgChar); colBuf.fill(bgColor); }
  function drawText(x, y, str, color) { x |= 0; y |= 0; for (let i = 0; i < str.length; i++) setCell(x + i, y, str[i], color); }
  function drawBox(x, y, w, h, color, title = '') {
    x |= 0; y |= 0; w |= 0; h |= 0;
    if (w < 2 || h < 2) return;
    setCell(x, y, '┌', color); setCell(x + w - 1, y, '┐', color);
    setCell(x, y + h - 1, '└', color); setCell(x + w - 1, y + h - 1, '┘', color);
    for (let i = 1; i < w - 1; i++) { setCell(x + i, y, '─', color); setCell(x + i, y + h - 1, '─', color); }
    for (let j = 1; j < h - 1; j++) { setCell(x, y + j, '│', color); setCell(x + w - 1, y + j, '│', color); }
    if (title && w > 6) drawText(x + 2, y, ' ' + title.slice(0, w - 6) + ' ', color);
  }

  __SCENES_CODE__

  function resize() {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = window.innerWidth, h = window.innerHeight;
    canvas.width = Math.floor(w * dpr); canvas.height = Math.floor(h * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    charH = sceneCharSize; charW = sceneCharSize * 0.6;
    cols = Math.max(40, Math.floor(w / charW));
    rows = Math.max(20, Math.floor(h / charH));
    charBuf = new Array(cols * rows).fill(' ');
    colBuf = new Array(cols * rows).fill('#000');
  }
  window.addEventListener('resize', resize);
  resize();

  function updateClk() {
    const now = new Date();
    document.getElementById('ct').textContent = now.toLocaleTimeString([], { hour12: false });
    document.getElementById('cd').textContent = now.toLocaleDateString([], { weekday: 'long', month: 'short', day: 'numeric' });
  }
  setInterval(updateClk, 1000); updateClk();

  let animTime = 0, lastTs = performance.now();
  function loop(now) {
    const dt = Math.min(0.05, (now - lastTs) / 1000); lastTs = now;
    animTime += dt * sceneSpeed;
    const scene = SCENES.find(s => s.id === activeSceneId) || SCENES[0];
    scene.render(animTime);
    ctx.fillStyle = '#030406';
    ctx.fillRect(0, 0, window.innerWidth, window.innerHeight);
    ctx.font = sceneCharSize + 'px ui-monospace, "Cascadia Code", "Fira Code", Menlo, Consolas, monospace';
    ctx.textBaseline = 'top';
    let lastCol = '';
    for (let y = 0; y < rows; y++) {
      const py = y * charH, off = y * cols;
      for (let x = 0; x < cols; x++) {
        const ch = charBuf[off + x];
        if (ch === ' ') continue;
        const c = colBuf[off + x];
        if (c !== lastCol) { ctx.fillStyle = c; lastCol = c; }
        ctx.fillText(ch, x * charW, py);
      }
    }
    requestAnimationFrame(loop);
  }
  requestAnimationFrame(loop);
})();
</script>
</body>
</html>
'@

  $out = $template.Replace('__CRT_OPACITY__', $crtOpacity).
    Replace('__CLOCK_DISPLAY__', $clockDisplay).
    Replace('__CHAR_SCALE__', "$Scale").
    Replace('__ANIM_SPEED__', $speedStr).
    Replace('__SCENE_ID__', $SceneId).
    Replace('__MATH_CODE__', $mathCode).
    Replace('__SCENES_CODE__', $scenesCode)

  [System.IO.File]::WriteAllText($OutHtmlPath, $out, [System.Text.UTF8Encoding]::new($false))
}

function Find-LivelyExecutable {
  $cmd = Get-Command livelycu.exe -ErrorAction SilentlyContinue
  if ($cmd) { return @{ Type = 'cli'; Path = $cmd.Source } }
  $candidates = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Lively Wallpaper\Lively.exe'),
    (Join-Path $env:ProgramFiles 'Lively Wallpaper\Lively.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Lively Wallpaper\Lively.exe')
  )
  foreach ($p in $candidates) {
    if ($p -and (Test-Path $p)) {
      $cli = Join-Path (Split-Path $p -Parent) 'livelycu.exe'
      if (Test-Path $cli) { return @{ Type = 'cli'; Path = $cli } }
      return @{ Type = 'exe'; Path = $p }
    }
  }
  return $null
}

function Set-WindowsStaticWallpaper {
  param([string]$ImagePath)
  $full = (Resolve-Path $ImagePath).Path
  Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class WallpaperNative {
  [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
  public static extern bool SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@
  [WallpaperNative]::SystemParametersInfo(20, 0, $full, 3) | Out-Null
  Write-Host "Applied static desktop wallpaper: $full" -ForegroundColor Green
}

if ($List) {
  $scenes = Get-ScenesFromHtml -HtmlPath $AsciiHtml
  Write-Host "Available ASCII.REST Wallpapers ($($scenes.Count)):" -ForegroundColor Cyan
  $scenes | ForEach-Object { Write-Host ("  {0,-22} [{1,-9}] {2}" -f $_.Id, $_.Cat, $_.Name) }
  exit 0
}

if ($FilePath) {
  if (-not (Test-Path $FilePath)) { throw "File not found: $FilePath" }
  $ext = [System.IO.Path]::GetExtension($FilePath).ToLowerInvariant()
  if ($ext -in @('.png', '.jpg', '.jpeg', '.bmp')) {
    Set-WindowsStaticWallpaper -ImagePath $FilePath
    exit 0
  }
  $targetHtml = (Resolve-Path $FilePath).Path
} else {
  if (-not (Test-Path $AsciiHtml)) { throw "ascii.html not found at $AsciiHtml" }
  $scenes = Get-ScenesFromHtml -HtmlPath $AsciiHtml
  if (-not $Scene) {
    Write-Host ""
    Write-Host "=== ASCII.REST Desktop Wallpaper Applier ($($scenes.Count) scenes) ===" -ForegroundColor Cyan
    Write-Host "Popular picks: night-coast, alpine-dawn, aurora-fjord, tokyo-rain, taj-dawn, donut-3d, black-hole, matrix-rain, synthwave, heatmap, ascii-clock" -ForegroundColor Gray
    Write-Host "(Or type 'list' to see all $($scenes.Count) IDs)" -ForegroundColor Gray
    while ($true) {
      $inputId = Read-Host "Enter scene ID or number [default: night-coast]"
      if ([string]::IsNullOrWhiteSpace($inputId)) { $Scene = 'night-coast'; break }
      if ($inputId.Trim().ToLower() -eq 'list') {
        $scenes | ForEach-Object -Begin { $i = 1 } -Process {
          Write-Host ("  {0,3}. {1,-22} [{2,-9}] {3}" -f $i, $_.Id, $_.Cat, $_.Name)
          $i++
        }
        continue
      }
      $num = 0
      if ([int]::TryParse($inputId, [ref]$num) -and $num -ge 1 -and $num -le $scenes.Count) {
        $Scene = $scenes[$num - 1].Id; break
      }
      if ($scenes.Id -contains $inputId.Trim()) {
        $Scene = $inputId.Trim(); break
      }
      Write-Host "Scene '$inputId' not found. Try again or type 'list'." -ForegroundColor Yellow
    }
  }
  $outFile = Join-Path $RootDir "desktop-wallpaper-$Scene.html"
  Write-Host "Building standalone 60 FPS wallpaper HTML for '$Scene'..." -ForegroundColor Cyan
  Build-StandaloneWallpaper -HtmlPath $AsciiHtml -SceneId $Scene -OutHtmlPath $outFile -ShowClock (-not $NoClock) -Scale $CharScale -AnimSpeed $Speed -CrtPct $Crt
  $targetHtml = $outFile
  Write-Host "Created: $targetHtml" -ForegroundColor Green
}

$lively = Find-LivelyExecutable
if (-not $lively) {
  Write-Host ""
  Write-Host "Lively Wallpaper is not detected on this PC." -ForegroundColor Yellow
  Write-Host "Lively Wallpaper (free, open-source) renders live 60 FPS HTML wallpapers behind your desktop icons." -ForegroundColor Gray
  $ans = Read-Host "Install Lively Wallpaper now via winget? (Y/N)"
  if ($ans -match '^[Yy]') {
    winget install --id rocksdanister.LivelyWallpaper -e
    $lively = Find-LivelyExecutable
  }
}

if ($lively) {
  Write-Host "Applying animated wallpaper to your Windows desktop via Lively Wallpaper..." -ForegroundColor Cyan
  if ($lively.Type -eq 'cli') {
    & $lively.Path setwp --file "$targetHtml"
  } else {
    Start-Process -FilePath $lively.Path -ArgumentList "setwp --file `"$targetHtml`""
  }
  Write-Host "Done! Animated wallpaper applied: $targetHtml" -ForegroundColor Green
} else {
  Write-Host ""
  Write-Host "No Lively Wallpaper installed yet. Your standalone animated HTML is ready at:" -ForegroundColor Yellow
  Write-Host "  $targetHtml" -ForegroundColor White
  Write-Host "You can drag-and-drop that file into Lively Wallpaper or Wallpaper Engine anytime," -ForegroundColor Gray
  Write-Host "or export a 1920x1080 .PNG from ascii.html and drag it onto Apply-Desktop-Wallpaper.bat." -ForegroundColor Gray
}
