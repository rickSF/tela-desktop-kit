# Re-apply the code page fix to the tela engine binaries (tela v0.5.19).
# Official v0.5.19 embeds an activeCodePage=UTF-8 manifest entry, which makes the
# process use code page 65001 while nvidia-smi still prints Chinese GPU process
# names in code page 936. tela then fails with Win32 error 1113.
# The manifest is plain text inside the (unsigned) exe, so this script blanks the
# 100-byte element in place with spaces. The resource size is unchanged.
#
# The bundle ships a thin launcher at bin\tela.exe and the real engine at
# bin\tela-engine.exe, so both are checked/patchable. Older copies only have
# bin\tela.exe as the engine itself.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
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
& (Join-Path $root 'bin\tela.exe') --version
