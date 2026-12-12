param([Parameter(Mandatory)][string]$Root)
# Points Tela Desktop at this bundle (models, cache, output) wherever the bundle folder is placed.
# Runs on every launch, so the bundle can be unzipped to any drive or folder:
#   - rewrites the settings file (models/cache/output) from the current location
#   - re-points absolute paths stored in old job records, so restored job cards still resolve
#   - drops the cached engine state when it describes another folder or an outdated version,
#     so the window re-reads the bundled engine (tela v0.5.19, already patched for Chinese Windows)
#   - skips the first-run wizard and keeps the engine update check off
$ErrorActionPreference = 'Stop'
$configDir = Join-Path $Root 'TelaDesktop\data\config'
New-Item -ItemType Directory -Force -Path $configDir | Out-Null
$file = Join-Path $configDir 'settings.json'
$j = [ordered]@{ schema = 1; paths = @{}; engine = @{}; download = @{}; ui = @{}; library = @{} }
if (Test-Path -LiteralPath $file) {
  # Windows PowerShell 5.1 has no ConvertFrom-Json -AsHashtable, so convert the parsed
  # object graph to ordered dictionaries explicitly. This keeps existing settings on
  # machines whose default `powershell.exe` is 5.1.
  function ConvertTo-Dict($v) {
    if ($null -eq $v) { return $null }
    if ($v -is [System.Management.Automation.PSCustomObject]) {
      $h = [ordered]@{}
      foreach ($p in $v.PSObject.Properties) { $h[$p.Name] = ConvertTo-Dict $p.Value }
      return $h
    }
    if ($v -is [System.Collections.IList]) {
      $a = @()
      foreach ($i in $v) { $a += ,(ConvertTo-Dict $i) }
      return $a
    }
    return $v
  }
  try { $j = ConvertTo-Dict (Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { }
}
foreach ($k in 'paths', 'engine', 'download', 'ui', 'library') {
  if (-not $j.Contains($k) -or -not ($j[$k] -is [System.Collections.IDictionary])) { $j[$k] = @{} }
}
$j['schema'] = 1
$j['paths']['models'] = Join-Path $Root 'models'
$j['paths']['cache'] = Join-Path $Root 'cache'
$j['paths']['output'] = Join-Path $Root 'output'
$j['paths']['comfyui'] = ''
$j['ui']['onboarded'] = $true
$j['ui']['checkOnStart'] = $false
if (-not $j['ui'].Contains('language')) { $j['ui']['language'] = 'zh-CN' }
[IO.File]::WriteAllText($file, ($j | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding $false))

# 1) Drop the stale runtime handle (it carries the previous machine's port, pid and token).
$p = Join-Path $Root 'TelaDesktop\data\config\instance.json'
if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue }

# 2) Drop the cached engine state if it still describes another folder or an outdated version.
$state = Join-Path $Root 'TelaDesktop\data\engines\tela\state.json'
if (Test-Path -LiteralPath $state) {
  $keep = $false
  try {
    $s = Get-Content -LiteralPath $state -Raw -Encoding UTF8 | ConvertFrom-Json
    $engineBin = Join-Path $Root 'bin'
    if ($s.externalPath -eq $engineBin -and $s.active -eq '0.5.19' -and -not $s.lastCheck.updateAvailable) { $keep = $true }
  } catch { $keep = $false }
  if (-not $keep) { Remove-Item -LiteralPath $state -Force -ErrorAction SilentlyContinue }
}

# 3) Re-point absolute paths inside old job records to this bundle folder.
#    Job records are plain JSON (argv, display paths and artifact paths). Walk the parsed
#    object and fix every string that points into a bundle-relative folder.
#    (PowerShell 5.1 has no -AsHashtable, so this uses plain PSCustomObject recursion.)
$script:RootPath = $Root
function Repair-Value($v) {
  if ($null -eq $v) { return $null }
  if ($v -is [string]) {
    $s = $v
    $at = ''
    if ($s.StartsWith('@')) { $at = '@'; $s = $s.Substring(1) }
    $m = [regex]::Match($s, '(?i)^[A-Za-z]:\\(?:[^\\]+\\)*?(output|models|cache|ffmpeg|bin|TelaDesktop)(\\.*)?$')
    if ($m.Success) { return ($at + $script:RootPath + '\' + $m.Groups[1].Value + $m.Groups[2].Value) }
    return $v
  }
  if ($v -is [System.Collections.IList]) {
    for ($i = 0; $i -lt $v.Count; $i++) { $v[$i] = Repair-Value $v[$i] }
    return $v
  }
  if ($v -is [System.Management.Automation.PSCustomObject]) {
    foreach ($p in $v.PSObject.Properties) { if ($p.IsSettable) { $p.Value = Repair-Value $p.Value } }
    return $v
  }
  return $v
}
#    PowerShell 5.1's ConvertTo-Json turns a one-element array into a plain object,
#    so those keys are wrapped back into arrays after serialising.
function Restore-Arrays([string]$json) {
  foreach ($k in 'loras', 'artifacts', 'refs', 'refmods', 'shots') {
    $pat = '"' + $k + '":\s*\{([^{}]*)\}'
    $rep = '"' + $k + '": [{$1}]'
    $json = [regex]::Replace($json, $pat, $rep)
  }
  return $json
}
$jobs = Join-Path $Root 'TelaDesktop\data\jobs'
if (Test-Path -LiteralPath $jobs) {
  Get-ChildItem -LiteralPath $jobs -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $jobFile = Join-Path $_.FullName 'job.json'
    if (-not (Test-Path -LiteralPath $jobFile)) { return }
    try {
      $obj = Get-Content -LiteralPath $jobFile -Raw -Encoding UTF8 | ConvertFrom-Json
      $before = ($obj | ConvertTo-Json -Depth 40 -Compress)
      $obj = Repair-Value $obj
      $after = ($obj | ConvertTo-Json -Depth 40 -Compress)
      if ($after -ne $before) {
        $out = Restore-Arrays ($obj | ConvertTo-Json -Depth 40)
        [IO.File]::WriteAllText($jobFile, $out, (New-Object System.Text.UTF8Encoding $false))
      }
    } catch { }
  }
}
