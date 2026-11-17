[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:ProgramData 'VALRYDE'),
    [string]$PostgreSQLBin = 'C:\Program Files\PostgreSQL\18\bin'
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$global:LASTEXITCODE = 0
& (Join-Path $root 'scripts\Install-DevelopmentPostgreSQL.ps1') @PSBoundParameters
$succeeded = $?
$delegatedExit = $LASTEXITCODE
if ($delegatedExit -ne 0) { exit $delegatedExit }
if (-not $succeeded) { exit 1 }
exit 0
