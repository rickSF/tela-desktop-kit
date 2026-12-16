param(
  [Parameter(Mandatory = $true)][string]$Root,
  [switch]$SkipEnginePatch   # kept for compatibility; engine check is read-only on v0.5.20+
)
# Applies the tela-desktop-kit overlay (v2.0.0, for tela v0.5.22 + Tela Desktop 0.11.x)
# to an assembled bundle. Idempotent: overwritten files are backed up first.
$ErrorActionPreference = 'Stop'

function Say([string]$m) { Write-Host "[kit] $m" }

$Root = (Resolve-Path -LiteralPath $Root).Path
$kit = Split-Path -Parent $PSScriptRoot
$payload = Join-Path $kit 'payload'

$running = Get-Process -Name TelaDesktop -ErrorAction SilentlyContinue | Where-Object {
  try { $_.Path -and $_.Path.StartsWith($Root, [StringComparison]::OrdinalIgnoreCase) } catch { $false }
}
if ($running) {
  Say 'Tela Desktop from this bundle is running. Close the window first, then run this again.'
  exit 1
}
if (-not (Test-Path -LiteralPath (Join-Path $Root 'bin'))) {
  Say "Not a tela bundle: missing $Root\bin"
  exit 1
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backupDir = Join-Path $Root ("_kit-backup\" + $stamp)
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Backup([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return }
  $rel = $path.Substring($Root.Length).TrimStart('\')
  $dst = Join-Path $backupDir $rel
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
  Copy-Item -LiteralPath $path -Destination $dst -Force
}

# 1) Engine layout: official release zips ship the engine as bin\tela.exe. Move it aside so the shim can take that name.
$engine = Join-Path $Root 'bin\tela-engine.exe'
$shimTarget = Join-Path $Root 'bin\tela.exe'
if (-not (Test-Path -LiteralPath $engine) -and (Test-Path -LiteralPath $shimTarget)) {
  $len = (Get-Item -LiteralPath $shimTarget).Length
  if ($len -gt 100MB) {
    Backup $shimTarget
    Move-Item -LiteralPath $shimTarget -Destination $engine -Force
    Say 'moved the original engine to bin\tela-engine.exe'
  }
}
if (-not (Test-Path -LiteralPath $engine)) {
  Say "Engine not found: $engine. Put tela v0.5.22's tela.exe there as tela-engine.exe first."
  exit 1
}

# 2) Launcher shim (storyboard prompt-text rebuild + --prompt stripping + legacy inline storyboard)
Backup $shimTarget
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $shimTarget) | Out-Null
Copy-Item -LiteralPath (Join-Path $payload 'bin\tela.exe') -Destination $shimTarget -Force
Say 'installed bin\tela.exe (launcher shim, v2)'

# 3) Desktop UI helper (Tela Desktop 0.11.x: queue detail "复用参数到工作台")
$dist = Join-Path $Root 'TelaDesktop\_internal\web\dist'
if (Test-Path -LiteralPath $dist) {
  $assets = Join-Path $dist 'assets'
  New-Item -ItemType Directory -Force -Path $assets | Out-Null
  # retire the 0.4.1-era patches if they are still lying around (dead on 0.11.x)
  foreach ($old in 'tela-reuse.js', 'tela-storyboard-editor.js', 'tela-extra.css', 'index-DFv_vTQJ.js', 'index-D1xmHgWc.css') {
    $p = Join-Path $assets $old
    if (Test-Path -LiteralPath $p) {
      Backup $p
      Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
      Say ("removed legacy UI asset " + $old)
    }
  }
  $enh = Join-Path $assets 'tela-enhance-0110.js'
  Backup $enh
  Copy-Item -LiteralPath (Join-Path $payload 'ui\tela-enhance-0110.js') -Destination $enh -Force
  Say 'installed assets\tela-enhance-0110.js'

  $index = Join-Path $dist 'index.html'
  if (Test-Path -LiteralPath $index) {
    $html = [IO.File]::ReadAllText($index)
    if ($html -notmatch 'tela-enhance-0110\.js') {
      Backup $index
      if ($html -match '</body>') {
        $html = [regex]::Replace($html, '</body>', '  <script src="/assets/tela-enhance-0110.js"></script>' + "`r`n  </body>", 1)
      } else {
        $html += "`r`n<script src=`"/assets/tela-enhance-0110.js`"></script>`r`n"
      }
      [IO.File]::WriteAllText($index, $html, (New-Object System.Text.UTF8Encoding $false))
      Say 'patched index.html (tela-enhance-0110.js)'
    } else {
      Say 'index.html already references tela-enhance-0110.js'
    }
  }
} else {
  Say 'TelaDesktop web dist not found; skipped UI helper (is Tela Desktop 0.11.x installed under <Root>\TelaDesktop?)'
}

# 4) Portable launcher script and maintenance scripts
$setupDst = Join-Path $Root 'TelaDesktop\portable-setup.ps1'
Backup $setupDst
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'portable-setup.ps1') -Destination $setupDst -Force
Say 'installed TelaDesktop\portable-setup.ps1'

$tools = Join-Path $Root 'tools'
New-Item -ItemType Directory -Force -Path $tools | Out-Null
foreach ($f in 'fix-engine.ps1', 'clean-for-share.ps1', 'tela-shim.cs') {
  $dst = Join-Path $tools $f
  Backup $dst
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $dst -Force
}
Copy-Item -LiteralPath (Join-Path $payload 'bin\tela.exe') -Destination (Join-Path $tools 'tela-shim.exe') -Force
foreach ($f in '修复引擎.bat', '打包前清理.bat', '启动图形界面.bat') {
  $dst = Join-Path $Root $f
  if (Test-Path -LiteralPath $dst) { Backup $dst }
  Copy-Item -LiteralPath (Join-Path $PSScriptRoot $f) -Destination $dst -Force
}
Say 'installed tools and launchers'

# 5) Agent skill
$skillDst = Join-Path $Root 'skills\tela-manju-bundle'
New-Item -ItemType Directory -Force -Path (Join-Path $skillDst 'references') | Out-Null
foreach ($rel in 'skills\tela-manju-bundle\SKILL.md', 'skills\tela-manju-bundle\references\h3-prompt-format.md') {
  $src = Join-Path $payload $rel
  if (-not (Test-Path -LiteralPath $src)) { continue }
  $dst = Join-Path $Root $rel
  Backup $dst
  Copy-Item -LiteralPath $src -Destination $dst -Force
}
Say 'installed skills\tela-manju-bundle'

# 6) Engine check (v0.5.20+ needs no code page patch; only older engines get the legacy fix)
$fix = Join-Path $Root 'tools\fix-engine.ps1'
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fix
if ($LASTEXITCODE -ne 0) { Say 'engine check failed'; exit $LASTEXITCODE }

# 7) Verify
$ver = & $shimTarget --version 2>&1
Say ("engine reports: " + ($ver -join ' '))
try {
  $reg = Get-ItemProperty -Path 'HKCU:\Software\TelaStudio' -ErrorAction SilentlyContinue
  if ($reg -and $reg.Version) { Say ("Tela Desktop registry version: " + $reg.Version) }
} catch { }
Say ("Done. Backup: " + $backupDir)
Say 'Next: double-click 启动图形界面.bat. Queue detail now has "↺ 复用参数到工作台"; library has native 一键复现.'