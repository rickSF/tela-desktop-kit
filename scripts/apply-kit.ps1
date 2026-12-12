param(
  [Parameter(Mandatory = $true)][string]$Root,
  [switch]$SkipEnginePatch
)
# Applies the tela-desktop-kit overlay to an assembled bundle.
# Idempotent: existing files are backed up once, index.html and the UI bundle are patched only if needed.
$ErrorActionPreference = 'Stop'

function Say([string]$m) { Write-Host "[kit] $m" }

$Root = (Resolve-Path -LiteralPath $Root).Path
$kit = Split-Path -Parent $PSScriptRoot
$payload = Join-Path $kit 'payload'

if (Get-Process -Name TelaDesktop -ErrorAction SilentlyContinue) {
  Say 'Tela Desktop is running. Close the window first, then run this again.'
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

# 1) Engine layout: old bundles ship the engine as bin\tela.exe. Move it aside so the shim can take that name.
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
  Say "Engine not found: $engine. Put tela v0.5.19's engine there first."
  exit 1
}

# 2) Launcher shim
Backup $shimTarget
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $shimTarget) | Out-Null
Copy-Item -LiteralPath (Join-Path $payload 'bin\tela.exe') -Destination $shimTarget -Force
Say 'installed bin\tela.exe (launcher shim)'

# 3) Desktop UI assets and patches
$dist = Join-Path $Root 'TelaDesktop\_internal\web\dist'
if (Test-Path -LiteralPath $dist) {
  $assets = Join-Path $dist 'assets'
  New-Item -ItemType Directory -Force -Path $assets | Out-Null
  foreach ($f in 'tela-reuse.js', 'tela-storyboard-editor.js', 'tela-extra.css') {
    $src = Join-Path $payload ("ui\" + $f)
    $dst = Join-Path $assets $f
    Backup $dst
    Copy-Item -LiteralPath $src -Destination $dst -Force
  }
  Say 'installed UI assets'

  $index = Join-Path $dist 'index.html'
  if (Test-Path -LiteralPath $index) {
    $html = [IO.File]::ReadAllText($index)
    $changed = $false
    if ($html -notmatch 'tela-extra.css') {
      $html = $html.Replace('</head>', '  <link rel="stylesheet" href="/assets/tela-extra.css">' + "`r`n  </head>")
      $changed = $true
    }
    if ($html -notmatch 'tela-reuse.js') {
      $html = $html.Replace('</head>', '  <script defer src="/assets/tela-reuse.js"></script>' + "`r`n  </head>")
      $changed = $true
    }
    if ($html -notmatch 'tela-storyboard-editor.js') {
      $html = $html.Replace('</head>', '  <script defer src="/assets/tela-storyboard-editor.js"></script>' + "`r`n  </head>")
      $changed = $true
    }
    if ($changed) {
      Backup $index
      [IO.File]::WriteAllText($index, $html, (New-Object System.Text.UTF8Encoding $false))
      Say 'patched index.html'
    }
  }

  # Expose the workbench draft store used by the reuse and storyboard-editor scripts.
  $bundles = Get-ChildItem -LiteralPath $assets -Filter 'index-*.js' -File | Where-Object { $_.Length -gt 300KB -and $_.Name -notlike '*.orig' }
  foreach ($b in $bundles) {
    $text = [IO.File]::ReadAllText($b.FullName)
    if ($text -match '__telaDraftStore') { continue }
    $anchor = '];function mb('
    $pos = $text.IndexOf($anchor, [StringComparison]::Ordinal)
    if ($pos -lt 0) {
      Say ("UI bundle " + $b.Name + " has no known anchor; storyboard editor and reuse will not load. Tela Desktop 0.4.1 is the tested version.")
      continue
    }
    $orig = $b.FullName + '.orig'
    if (-not (Test-Path -LiteralPath $orig)) { Copy-Item -LiteralPath $b.FullName -Destination $orig -Force }
    $text = $text.Insert($pos + 2, 'window.__telaDraftStore=Je;')
    [IO.File]::WriteAllText($b.FullName, $text, (New-Object System.Text.UTF8Encoding $false))
    Say ("patched " + $b.Name + " (draft store)")
  }
} else {
  Say 'TelaDesktop web dist not found; skipped UI patches'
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

# 6) Engine code page patch (v0.5.19 on Chinese Windows)
if (-not $SkipEnginePatch) {
  $fix = Join-Path $Root 'tools\fix-engine.ps1'
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $fix
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

# 7) Verify
$ver = & $shimTarget --version 2>&1
Say ("engine reports: " + ($ver -join ' '))
Say ("Done. Backup: " + $backupDir)
Say 'Next: double-click 启动图形界面.bat (or run 修复引擎.bat if the engine was replaced later).'
