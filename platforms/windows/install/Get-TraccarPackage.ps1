[CmdletBinding()]
param([string]$StageDirectory = (Join-Path $env:LOCALAPPDATA 'VALRYDE\staging\traccar-6.16.0'))
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$global:LASTEXITCODE = 0
& (Join-Path $root 'scripts\Get-TraccarPackage.ps1') @PSBoundParameters
$succeeded = $?
$delegatedExit = $LASTEXITCODE
if ($delegatedExit -ne 0) { exit $delegatedExit }
if (-not $succeeded) { exit 1 }
exit 0
