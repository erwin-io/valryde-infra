<#
.SYNOPSIS
  Install, start, stop, inspect or uninstall the manual-on-demand synthetic 01K simulator.
.DESCRIPTION
  No admin account/password is stored. Installation never starts telemetry.
  Start requires explicit acknowledgement and confirmation that the five
  synthetic device IDs are registered/shared, Bridge ready, and demo isolated
  or clearly disclosed. Runs as the current interactive user; no automatic
  login/startup task, no elevated service, no physical-device ID input.
.EXAMPLE
  .\Manage-01KSimulator.ps1 -Action Validate
.EXAMPLE
  .\Manage-01KSimulator.ps1 -Action Install
.EXAMPLE
  .\Manage-01KSimulator.ps1 -Action Start -ConfirmFiveDevicesReady -AcknowledgeSyntheticDemo
.EXAMPLE
  .\Manage-01KSimulator.ps1 -Action Stop
#>
[CmdletBinding()]
param(
  [ValidateSet('Validate','Install','Start','Stop','Status','Uninstall')]
  [string]$Action='Validate',
  [ValidateSet('01K','04L')][string]$Profile='01K',
  [switch]$ConfirmFiveDevicesReady,
  [switch]$ConfirmDevicesReady,
  [switch]$AcknowledgeSyntheticDemo
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$taskName='VALRYDE-SIM-{0}-HEADLESS' -f $Profile
$taskPath='\'
$root=(Resolve-Path -LiteralPath $PSScriptRoot).Path
$entry=Join-Path $root 'simulator.mjs'
$logDir=Join-Path $env:LOCALAPPDATA $(if($Profile -eq '01K'){'VALRYDE\GPS-Simulator\logs'}else{'VALRYDE\GPS-Simulator-04L\logs'})
$description=if($Profile -eq '01K'){'VALRYDE synthetic five-device 01K demonstration (manual on-demand only)'}else{'VALRYDE synthetic two-device 04L controlled demonstration (manual on-demand only)'}
# Preserve normal PATH precedence if multiple Node installations exist.
$node=Get-Command node.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
if ($node -isnot [string] -or [string]::IsNullOrWhiteSpace($node) -or -not (Test-Path -LiteralPath $node -PathType Leaf)) {
  throw 'A usable Node.js executable was not resolved from PATH.'
}
# Native --version avoids Windows PowerShell 5.1 quote mangling of JS expressions.
$version=& $node --version
if ($LASTEXITCODE -ne 0 -or $version -isnot [string]) { throw 'Node.js version could not be read.' }
$parsed=[regex]::Match($version.Trim(), '^v([0-9]+)\.[0-9]+\.[0-9]+$')
if (-not $parsed.Success -or [int]$parsed.Groups[1].Value -lt 24) { throw 'Install Node.js 24 LTS before using this simulator.' }
if (-not (Test-Path -LiteralPath $entry -PathType Leaf)) { throw 'Simulator entrypoint missing.' }
if ($entry.Contains('"') -or $logDir.Contains('"')) { throw 'Unsafe path.' }
$profileArgument=if($Profile -eq '04L'){' --profile=04L'}else{''}
$arguments='"{0}" --run --acknowledge-synthetic-demo "--log-dir={1}"{2}' -f $entry,$logDir,$profileArgument
function Find-Task { Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue }
function Assert-OwnTask($Task) {
  if ($null -eq $Task) { throw 'Simulator is not installed. Run -Action Install.' }
  if (@($Task.Actions).Count -ne 1 -or $Task.Description -ne $description -or
      $Task.Actions[0].Execute -ne $node -or $Task.Actions[0].Arguments -ne $arguments -or
      $Task.Actions[0].WorkingDirectory -ne $root) {
    throw 'Existing task differs from this checkout. Refusing to modify or run it.'
  }
}
function Invoke-Validate {
  & $node --check $entry
  if ($LASTEXITCODE -ne 0) { throw 'Node.js syntax validation failed.' }
  & $node $entry --dry-run --ticks=1 "--profile=$Profile"
  if ($LASTEXITCODE -ne 0) { throw 'Safe dry-run failed.' }
}
function Assert-Readiness {
  if (-not ($ConfirmDevicesReady -or ($Profile -eq '01K' -and $ConfirmFiveDevicesReady)) -or -not $AcknowledgeSyntheticDemo) {
    throw 'Start requires -ConfirmDevicesReady (or -ConfirmFiveDevicesReady for 01K) and -AcknowledgeSyntheticDemo. Confirm registrations/share, approved demo isolation/disclosure and ready Bridge first.'
  }
  if($Profile -eq '04L' -and -not (Test-Path -LiteralPath (Join-Path $root 'config-04l.local.json') -PathType Leaf)){throw 'A private, approved 04L test configuration is required.'}
  $traccar=Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:8082/api/server' -TimeoutSec 5
  if ($traccar.StatusCode -ne 200) { throw 'Local Traccar health unavailable.' }
  $health=Invoke-RestMethod -Uri 'http://127.0.0.1:8091/health' -TimeoutSec 5
  if($health.state -ne 'RUNNING' -or $health.persistence.leaseHeld -ne $true -or $health.persistence.recoveryReady -ne $true) {
    throw 'Bridge is not holding a ready tracking lease.'
  }
  $tcp=New-Object System.Net.Sockets.TcpClient
  try { if(-not $tcp.ConnectAsync('127.0.0.1',5055).Wait(1500) -or -not $tcp.Connected){throw 'OsmAnd 5055 is unavailable.'} } finally {$tcp.Dispose()}
}
switch($Action){
  'Validate' { Invoke-Validate; break }
  'Install' {
    Invoke-Validate
    $existing=Find-Task
    if($null -ne $existing){Assert-OwnTask $existing;Write-Output 'Already installed; no changes made or telemetry started.';break}
    $currentUser=[System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $taskAction=New-ScheduledTaskAction -Execute $node -Argument $arguments -WorkingDirectory $root
    $principal=New-ScheduledTaskPrincipal -UserId $currentUser -LogonType Interactive -RunLevel Limited
    $settings=New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
    Register-ScheduledTask -TaskName $taskName -TaskPath $taskPath -Description $description -Action $taskAction -Principal $principal -Settings $settings | Out-Null
    $created=Find-Task;Assert-OwnTask $created
    Write-Output 'Installed as an on-demand task, not running. No automatic trigger.'
    break
  }
  'Start' {
    $task=Find-Task;Assert-OwnTask $task
    if($task.State -eq 'Running'){Write-Output 'Simulator is already running.';break}
    Assert-Readiness
    Start-ScheduledTask -TaskName $taskName -TaskPath $taskPath
    Write-Output "Simulator start requested. Check -Action Status and logs in $logDir"
    break
  }
  'Stop' {
    $task=Find-Task;Assert-OwnTask $task
    if($task.State -eq 'Running'){Stop-ScheduledTask -TaskName $taskName -TaskPath $taskPath}
    Write-Output 'Simulator stop requested; no more telemetry after the task exits. Existing positions expire naturally.'
    break
  }
  'Status' {
    $task=Find-Task
    if($null -eq $task){Write-Output 'Not installed.';break}
    Assert-OwnTask $task
    $info=Get-ScheduledTaskInfo -TaskName $taskName -TaskPath $taskPath
    [pscustomobject]@{Task=$taskName;State=$task.State;LastRunTime=$info.LastRunTime;LastTaskResult=$info.LastTaskResult;LogDirectory=$logDir}
    break
  }
  'Uninstall' {
    $task=Find-Task
    if($null -eq $task){Write-Output 'Already uninstalled.';break}
    Assert-OwnTask $task
    if($task.State -eq 'Running'){Stop-ScheduledTask -TaskName $taskName -TaskPath $taskPath}
    Unregister-ScheduledTask -TaskName $taskName -TaskPath $taskPath -Confirm:$false
    Write-Output "Simulator task uninstalled; source, logs and device records untouched."
    break
  }
}
