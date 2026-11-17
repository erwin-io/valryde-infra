[CmdletBinding()]
param(
    [int]$MinimumAvailableMiB = 4096,
    [int]$ExpectedDeploymentGiB = 17,
    [int]$MinimumRemainingDiskGiB = 20
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$global:LASTEXITCODE = 0
& (Join-Path $root 'scripts\Test-DeploymentPreflight.ps1') @PSBoundParameters
$succeeded = $?
$delegatedExit = $LASTEXITCODE
if ($delegatedExit -ne 0) { exit $delegatedExit }
if (-not $succeeded) { exit 1 }
exit 0
