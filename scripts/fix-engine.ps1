# Engine check / legacy code page fix for the tela engine in this bundle.
#
# tela v0.5.20 and later (the bundle ships v0.5.22, CUDA 13.4 build) fixed the
# Chinese Windows startup crash upstream (upstream issues #260/#262): the exe no
# longer embeds <activeCodePage>UTF-8</activeCodePage>, so NO patch is needed on
# v0.5.20+ (Win32 error 1113 should not happen any more).
#
# This script therefore only verifies the bundled engine. If someone dropped in
# an OLD engine (< 0.5.20) it still applies the old in-place manifest fix.
# The bundle ships a thin launcher at bin\tela.exe and the real engine at
# bin\tela-engine.exe, so both are checked/patchable.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$shim = Join-Path $root 'bin\tela.exe'
if (-not (Test-Path -LiteralPath $shim)) { Write-Host "bin\tela.exe not found: $shim"; exit 1 }
$verText = ''
try { $verText = (& $shim --version 2>&1 | Out-String).Trim() } catch { $verText = '' }
Write-Host ("engine: " + $verText)
$m = [regex]::Match($verText, '(\d+)\.(\d+)\.(\d+)')
if ($m.Success) {
  $maj = [int]$m.Groups[1].Value; $min = [int]$m.Groups[2].Value; $pat = [int]$m.Groups[3].Value
  if ($maj -gt 0 -or $min -gt 5 -or ($min -eq 5 -and $pat -ge 20)) {
    Write-Host 'OK: tela v0.5.20+ has the Chinese Windows fix upstream; no patch is needed.'
    Write-Host '如果生成正常，不需要运行本脚本。'
    exit 0
  }
  Write-Host ("old engine " + $m.Value + " detected; applying the legacy v0.5.19 code page fix...")
}

$targets = @(
  (Join-Path $root 'bin\tela-engine.exe'),
  (Join-Path $root 'bin\tela.exe')
)
$elem = '<activeCodePage xmlns="http://schemas.microsoft.com/SMI/2019/WindowsSettings">UTF-8</activeCodePage>'
$patched = 0
foreach ($exe in $targets) {
  if (-not (Test-Path -LiteralPath $exe)) { continue }
  if ((Get-Item -LiteralPath $exe).Length -lt 100MB) {
    Write-Host "skip (launcher shim): $exe"
    continue
  }
  $bytes = [IO.File]::ReadAllBytes($exe)
  # ISO-8859-1 maps one byte to one character, so char index == byte index
  $text = [Text.Encoding]::GetEncoding(28591).GetString($bytes)
  $idx = $text.IndexOf($elem, [StringComparison]::Ordinal)
  if ($idx -lt 0) {
    Write-Host "already fixed: $exe"
    continue
  }
  $backup = Join-Path $env:TEMP ("tela-executable-backup-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".exe")
  Copy-Item -LiteralPath $exe -Destination $backup -Force
  for ($i = 0; $i -lt $elem.Length; $i++) { $bytes[$idx + $i] = 0x20 }
  [IO.File]::WriteAllBytes($exe, $bytes)
  $check = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes($exe))
  if ($check.IndexOf($elem, [StringComparison]::Ordinal) -ge 0) { Write-Host "patch did not apply: $exe"; exit 1 }
  Write-Host "patched at offset $idx (backup saved to $backup)"
  $patched++
}
if ($patched -eq 0) { Write-Host 'nothing to do' }
& $shim --version