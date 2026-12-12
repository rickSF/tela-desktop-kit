param(
  [string]$Out = ''
)
# Rebuilds payload\bin\tela.exe from scripts\tela-shim.cs.
# Requires Windows PowerShell/.NET Framework 4.x (csc.exe); no Visual Studio needed.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
if (-not $Out) { $Out = Join-Path $repo 'payload\bin\tela.exe' }
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path -LiteralPath $csc)) {
  $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
}
if (-not (Test-Path -LiteralPath $csc)) { throw 'csc.exe (.NET Framework 4.x) not found' }
$src = Join-Path $PSScriptRoot 'tela-shim.cs'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Out) | Out-Null
& $csc /nologo /optimize+ /r:System.Web.Extensions.dll /out:$Out $src
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $Out --version
