param([Parameter(Mandatory)][string]$Root)
# Prepares this bundle for sharing: removes per-machine runtime state, keeps job records and outputs.
# Close the Tela Desktop window before running this.
$ErrorActionPreference = 'Stop'
if (Get-Process -Name TelaDesktop -ErrorAction SilentlyContinue) {
  Write-Host "Tela Desktop is still running. Close the window first, then run this again."
  exit 1
}
$data = Join-Path $Root 'TelaDesktop\data'
$before = 0
if (Test-Path -LiteralPath $data) { $before = (Get-ChildItem -LiteralPath $data -Recurse -File | Measure-Object Length -Sum).Sum }

foreach ($rel in 'webview', 'logs') {
  $p = Join-Path $data $rel
  if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction SilentlyContinue }
}
$downloads = Join-Path $data 'downloads'
if (Test-Path -LiteralPath $downloads) { Get-ChildItem -LiteralPath $downloads -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
foreach ($rel in 'config\instance.json', 'engines\tela\state.json') {
  $p = Join-Path $data $rel
  if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue }
}

# Blank out machine-specific paths; the launcher fills them in from the folder it runs in.
$settings = Join-Path $data 'config\settings.json'
if (Test-Path -LiteralPath $settings) {
  $s = Get-Content -LiteralPath $settings -Raw -Encoding UTF8 | ConvertFrom-Json
  foreach ($p in $s.PSObject.Properties) { if ($p.IsSettable -and $p.Value -is [System.Management.Automation.PSCustomObject] -and $p.Name -eq 'paths') {
    foreach ($q in $p.Value.PSObject.Properties) { if ($q.IsSettable) { $q.Value = '' } }
  } }
  [IO.File]::WriteAllText($settings, ($s | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding $false))
}

$after = 0
if (Test-Path -LiteralPath $data) { $after = (Get-ChildItem -LiteralPath $data -Recurse -File | Measure-Object Length -Sum).Sum }
Write-Host ("clean: {0} MB removed, job records and output kept" -f [math]::Round(($before - $after) / 1MB, 1))
