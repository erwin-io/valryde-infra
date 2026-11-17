[CmdletBinding()]
param(
    [ValidateSet('Backup','RestoreCheck')][string]$Action='Backup',
    [string]$OutputDirectory='C:\ProgramData\VALRYDE\backups',
    [string]$Archive,
    [string]$RestoreDatabase
)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
. (Join-Path $root 'scripts\Development-Common.ps1')
$script:secretValues=@()
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
if(-not ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administrator token required to protect backup output'}
$service=Get-CimInstance Win32_Service -Filter "Name='valryde-traccar-postgresql'"
if($service.PathName -notlike '*C:\ProgramData\VALRYDE\TraccarPostgreSQL\data*'){throw 'Dedicated cluster path guard failed'}
$output=[IO.Path]::GetFullPath($OutputDirectory).TrimEnd('\')
if($output -ne 'C:\ProgramData\VALRYDE\backups'){throw 'Only standard protected output directory is supported by this adapter'}
Assert-NoReparseAncestor $output
Add-Type -AssemblyName System.Security
$plain=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes('C:\ProgramData\VALRYDE\secrets\development.dpapi'),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
$credentials=[Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
$script:secretValues=@($credentials.PgAdminPassword,$credentials.PgServicePassword)
$bin='C:\Program Files\PostgreSQL\18\bin'
$env:PGPASSWORD=$credentials.PgAdminPassword
$env:PGCONNECT_TIMEOUT='5'
$connection=@('-h','127.0.0.1','-p','5434','-U','valryde_pg_admin')
function Query([string]$SQL,[string]$Database='traccar_db') {Native (Join-Path $bin 'psql.exe') ($connection+@('-X','-A','-t','-v','ON_ERROR_STOP=1','-d',$Database,'-c',$SQL))}
try {
    $proof=Query 'SELECT current_database(),inet_server_addr(),inet_server_port();'
    if($proof -ne 'traccar_db|127.0.0.1|5434'){throw 'Database identity mismatch'}
    if($Action -eq 'Backup'){
        Protect-Directory $output $false
        $size=[long](Query 'SELECT pg_database_size(current_database());')
        if((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace -lt (20GB+2*$size)){throw 'Backup growth plus 20GiB reserve unavailable'}
        $Archive=Join-Path $output ('traccar-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fffffff')+'.dump')
        if(Test-Path -LiteralPath $Archive){throw 'Backup output exists'}
        $null=Native (Join-Path $bin 'pg_dump.exe') ($connection+@('-d','traccar_db','-Fc','-f',$Archive))
        $null=Native (Join-Path $bin 'pg_restore.exe') @('--list',$Archive)
        $hash=(Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash
        Set-Content -LiteralPath ($Archive+'.sha256') -Value $hash -Encoding ascii
        [pscustomobject]@{Outcome='BACKUP_CREATED';Path=$Archive;SHA256=$hash;RetentionDeletion=$false;OffHostCopy='NOT_CONFIGURED'} | ConvertTo-Json
    } else {
        if($RestoreDatabase -notmatch '^valryde_restore_[a-z0-9_]{1,30}$'){throw 'Unused valryde_restore_NAME database required; live restore forbidden'}
        if(-not $Archive){throw 'Supply archive path'}
        $Archive=[IO.Path]::GetFullPath($Archive)
        if((Split-Path -Parent $Archive) -ne $output -or (Get-Item -LiteralPath $Archive).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Archive must be a regular file in protected output directory'}
        if((Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ne (Get-Content -LiteralPath ($Archive+'.sha256') -Raw).Trim()){throw 'Backup digest mismatch'}
        $estimate=[math]::Max(3*[long](Query 'SELECT pg_database_size(current_database());'),20*(Get-Item -LiteralPath $Archive).Length)
        if((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace -lt (20GB+$estimate)){throw 'Restore growth/WAL estimate plus 20GiB reserve unavailable'}
        $null=Native (Join-Path $bin 'pg_restore.exe') @('--list',$Archive)
        if([int](Query "SELECT count(*) FROM pg_database WHERE datname='$RestoreDatabase';" 'postgres') -ne 0){throw 'Restore target exists; never overwrite/drop'}
        $null=Query "CREATE DATABASE $RestoreDatabase OWNER traccar_svc TEMPLATE template0;" 'postgres'
        $null=Query "REVOKE ALL ON DATABASE $RestoreDatabase FROM PUBLIC;" 'postgres'
        $null=Native (Join-Path $bin 'pg_restore.exe') ($connection+@('-d',$RestoreDatabase,'--no-owner','--no-privileges','--role=traccar_svc','--single-transaction',$Archive))
        $tables=[int](Query "SELECT count(*) FROM information_schema.tables WHERE table_schema='public';" $RestoreDatabase)
        if($tables -lt 10){throw 'Restored Traccar schema unavailable'}
        $counts=Query 'SELECT (SELECT count(*) FROM tc_devices),(SELECT count(*) FROM tc_positions);' $RestoreDatabase
        [pscustomobject]@{Outcome='ISOLATED_RESTORE_COMPLETED';Database=$RestoreDatabase;PublicTables=$tables;DeviceAndPositionCounts=$counts;TargetRetained=$true;SnapshotComparison='COMPARE_WITH_BACKUP_WINDOW';OriginalOverwritten=$false} | ConvertTo-Json
    }
} finally {Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue}
