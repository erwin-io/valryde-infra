[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$os=Get-CimInstance Win32_OperatingSystem
if(-not [Environment]::Is64BitOperatingSystem){throw '64-bit Windows required'}
if([int]$os.BuildNumber -lt 22000){throw 'Windows 11 baseline required; Windows 10 requires a separately reviewed supported/ESU profile'}
$bin='C:\Program Files\PostgreSQL\18\bin'
foreach($name in @('postgres','initdb','pg_ctl','psql','pg_dump','pg_restore')){
    if(-not (Test-Path -LiteralPath (Join-Path $bin ($name+'.exe')))){throw ('Missing PostgreSQL prerequisite: '+$name)}
}
$version=& (Join-Path $bin 'postgres.exe') --version
if($LASTEXITCODE -ne 0 -or $version -notmatch '^postgres \(PostgreSQL\) 18\.6(?:\s|$)'){throw 'Expected tested PostgreSQL 18.6 Windows binaries'}
$python=Get-Command python.exe -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
[pscustomobject]@{Outcome='PREREQUISITES_PRESENT';OS=$os.Caption;PostgreSQL=$version;Python=$python;Note='Read-only; run installation preflight separately'} | ConvertTo-Json
