$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '..\..\scripts\Development-Common.ps1')
# Every OS discovery call in the guard is replaced; no real service/installer/secret access.
$script:existingPaths=@(); $script:serviceExists=$false; $script:reparse=$false
function Test-Path { param($LiteralPath) return ($LiteralPath -in $script:existingPaths) }
function Get-Item { param($LiteralPath,[switch]$Force,$ErrorAction) if($LiteralPath -in $script:existingPaths){[pscustomobject]@{Attributes=if($script:reparse){[IO.FileAttributes]::ReparsePoint}else{[IO.FileAttributes]::Directory}}} }
function Get-Service { param($Name,$ErrorAction) if($script:serviceExists){[pscustomobject]@{Name='existing'}} }
function Get-CimInstance { param($ClassName,$Filter) return $script:pg }
$argsBase=@{RuntimeRoot='C:\ProgramData\VALRYDE';PostgreSQLBin='C:\Program Files\PostgreSQL\18\bin'}
$script:pg=[pscustomobject]@{State='Running';StartName='NT AUTHORITY\NetworkService';PathName='"C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" runservice -N "valryde-traccar-postgresql" -D "C:\ProgramData\VALRYDE\TraccarPostgreSQL\data" -w'}
$passed=0
function Reject([scriptblock]$Action,[string]$Expected){
    try { & $Action } catch { if($_.Exception.Message -like "*$Expected*"){$script:passed++;return};throw }
    throw "Guard failed to reject: $Expected"
}
Assert-FreshWindowsInstallation -Stage PostgreSQL @argsBase; $passed++
foreach($path in @('C:\ProgramData\VALRYDE\TraccarPostgreSQL','C:\ProgramData\VALRYDE\secrets\development.dpapi','C:\Program Files\Traccar')){
    $script:existingPaths=@($path)
    Reject {Assert-FreshWindowsInstallation -Stage PostgreSQL @argsBase} 'Existing or partial'
}
$script:existingPaths=@();$script:serviceExists=$true
Reject {Assert-FreshWindowsInstallation -Stage PostgreSQL @argsBase} 'Existing dedicated service'
Reject {Assert-FreshWindowsInstallation -Stage Traccar @argsBase} 'Existing Traccar'
$script:serviceExists=$false
Reject {Assert-FreshWindowsInstallation -Stage PostgreSQL -RuntimeRoot 'D:\other' -PostgreSQLBin $argsBase.PostgreSQLBin} 'Unsupported Windows layout'
$script:existingPaths=@('C:\ProgramData');$script:reparse=$true
Reject {Assert-FreshWindowsInstallation -Stage PostgreSQL @argsBase} 'Reparse-point'
$script:existingPaths=@();$script:reparse=$false
Assert-FreshWindowsInstallation -Stage Traccar @argsBase; $passed++
$script:pg.PathName='"C:\Program Files\PostgreSQL\18\bin\pg_ctl.exe" -D "C:\Program Files\PostgreSQL\18\data"'
Reject {Assert-FreshWindowsInstallation -Stage Traccar @argsBase} 'prerequisite identity/path/state'
$script:existingPaths=@('C:\ProgramData\VALRYDE\backups');$script:reparse=$true
Reject {Assert-NoReparseAncestor 'C:\ProgramData\VALRYDE\backups\sample.dump'} 'Reparse-point'
$script:existingPaths=@('C:\ProgramData\VALRYDE\TraccarPostgreSQL\data')
Reject {Assert-FreshWindowsInstallation -Stage Traccar @argsBase} 'Reparse-point'
$versionPattern='^postgres \(PostgreSQL\) 18\.6(?:\s|$)'
if('postgres (PostgreSQL) 18.6' -notmatch $versionPattern){throw 'Exact PG version rejected'}
foreach($bad in @('postgres (PostgreSQL) 18.60','postgres (PostgreSQL) 18.6.1','postgres (PostgreSQL) 18.7')){
    if($bad -match $versionPattern){throw 'Non-pinned PG version accepted'}
}
$passed++
# Guard ordering prevents the old catch/report path from replacing historical evidence.
foreach($file in @('Install-DevelopmentPostgreSQL.ps1','Install-DevelopmentTraccar.ps1')){
    $source=[IO.File]::ReadAllText((Join-Path $PSScriptRoot ('..\..\scripts\'+$file)))
    $guard=$source.IndexOf('Assert-FreshWindowsInstallation -Stage')
    if($guard -lt 0 -or $guard -gt $source.IndexOf('$reportPath')){throw "Missing or late guard in $file"}
    $passed++
}
[pscustomobject]@{Outcome='OFFLINE_INSTALL_GUARDS_PASSED';Assertions=$passed;RuntimeActions=$false} | ConvertTo-Json
