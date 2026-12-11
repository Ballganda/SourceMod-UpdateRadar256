# Compiles scripting\*.sp into plugins\*.smx with the spcomp of a SourceMod install.
#   .\build.ps1            compile only
#   .\build.ps1 -Deploy    compile, then copy the .smx files to that install's plugins folder
param(
    [switch]$Deploy,
    [string]$SourceModDir = $(if ($env:SOURCEMOD_DIR) { $env:SOURCEMOD_DIR } else { 'C:\Users\user\cssds\cstrike\addons\sourcemod' })
)

$spcomp = Join-Path $SourceModDir 'scripting\spcomp.exe'
if (-not (Test-Path $spcomp)) { Write-Error "spcomp not found at $spcomp"; exit 1 }

$out = Join-Path $PSScriptRoot 'plugins'
New-Item -ItemType Directory -Force $out | Out-Null

$failed = 0
foreach ($sp in Get-ChildItem (Join-Path $PSScriptRoot 'scripting') -Filter *.sp) {
    $smx = Join-Path $out ($sp.BaseName + '.smx')
    $log = & $spcomp $sp.FullName "-i$SourceModDir\scripting\include" "-o$smx"
    $log | Write-Host
    if ($LASTEXITCODE -ne 0 -or ($log -match 'warning')) { $failed++; continue }
    if ($Deploy) {
        Copy-Item $smx (Join-Path $SourceModDir 'plugins') -Force
        Write-Host "Deployed $($sp.BaseName).smx"
    }
}
if ($failed) { Write-Error "$failed plugin(s) failed to compile cleanly"; exit 1 }
