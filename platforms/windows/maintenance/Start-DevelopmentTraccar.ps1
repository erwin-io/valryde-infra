[CmdletBinding()]
param([string]$TraccarRoot='C:\Program Files\Traccar',[string]$RuntimeRoot=(Join-Path $env:ProgramData 'VALRYDE'))
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$global:LASTEXITCODE = 0
& (Join-Path $root 'scripts\Start-DevelopmentTraccar.ps1') @PSBoundParameters
$succeeded = $?
$delegatedExit = $LASTEXITCODE
if ($delegatedExit -ne 0) { exit $delegatedExit }
if (-not $succeeded) { exit 1 }
exit 0
