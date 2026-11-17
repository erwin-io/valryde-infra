[CmdletBinding()]
param(
    [string]$RuntimeRoot=(Join-Path $env:ProgramData 'VALRYDE'),
    [string]$TraccarRoot='C:\Program Files\Traccar',
    [string]$Installer=(Join-Path $env:LOCALAPPDATA 'VALRYDE\staging\traccar-6.16.0\traccar-setup.exe'),
    [string]$PostgreSQLBin='C:\Program Files\PostgreSQL\18\bin'
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$global:LASTEXITCODE = 0
& (Join-Path $root 'scripts\Install-DevelopmentTraccar.ps1') @PSBoundParameters
$succeeded = $?
$delegatedExit = $LASTEXITCODE
if ($delegatedExit -ne 0) { exit $delegatedExit }
if (-not $succeeded) { exit 1 }
exit 0
