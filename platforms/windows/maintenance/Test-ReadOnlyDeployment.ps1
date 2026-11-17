[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ReportPath)
$ErrorActionPreference='Stop'
if(Test-Path -LiteralPath $ReportPath){throw 'Evidence exists; choose a new path'}
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
. (Join-Path $root 'scripts\Development-Common.ps1')
$script:secretValues=@()
function Service-Snapshot {
    @(Get-CimInstance Win32_Service | Where-Object {$_.Name -in @('traccar','valryde-traccar-postgresql','postgresql-x64-16','postgresql-x64-18')} |
        Select-Object Name,State,StartMode,StartName,ProcessId,PathName)
}
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Scope='READ_ONLY_EXISTING_DEPLOYMENT';TelemetryWrites=$false;AccountChanges=$false;ServicesBefore=(Service-Snapshot)}
$oldPassword=$env:PGPASSWORD; $oldTimeout=$env:PGCONNECT_TIMEOUT
try {
    $report.Memory=Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory | Select-Object AvailableMBytes,CommittedBytes,CommitLimit,PercentCommittedBytesInUse
    $report.Disk=Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" | Select-Object FreeSpace,Size
    $report.Listeners=@(Get-NetTCPConnection -State Listen | Where-Object LocalPort -in @(5432,5433,5434,8082,5055) | Select-Object LocalAddress,LocalPort,OwningProcess)
    $report.Version=(Invoke-RestMethod 'http://127.0.0.1:8082/api/server' -TimeoutSec 10).version
    # Read ONLY the deployed JDBC service credential; no DPAPI/admin account fields.
    $settings=New-Object Xml.XmlReaderSettings
    $settings.DtdProcessing=[Xml.DtdProcessing]::Ignore; $settings.XmlResolver=$null
    $reader=[Xml.XmlReader]::Create('C:\Program Files\Traccar\conf\traccar.xml',$settings)
    $document=New-Object Xml.XmlDocument
    try {$document.Load($reader)} finally {$reader.Dispose()}
    if($document.SelectSingleNode("/properties/entry[@key='database.url']").InnerText -ne 'jdbc:postgresql://127.0.0.1:5434/traccar_db?sslmode=disable' -or
       $document.SelectSingleNode("/properties/entry[@key='database.user']").InnerText -ne 'traccar_svc'){throw 'JDBC_IDENTITY_MISMATCH'}
    $env:PGPASSWORD=$document.SelectSingleNode("/properties/entry[@key='database.password']").InnerText
    $script:secretValues=@($env:PGPASSWORD)
    $env:PGCONNECT_TIMEOUT='5'
    $sql=@'
BEGIN READ ONLY;
SET LOCAL statement_timeout='5s';
SELECT json_build_object(
 'database',current_database(),'role',current_user,'address',inet_server_addr(),'port',inet_server_port(),
 'serverVersion',current_setting('server_version'),'transactionReadOnly',current_setting('transaction_read_only'),
 'maxConnections',current_setting('max_connections'),'sharedBuffers',current_setting('shared_buffers'),
 'roleFlags',(SELECT json_build_object('superuser',rolsuper,'createDb',rolcreatedb,'createRole',rolcreaterole,'replication',rolreplication,'connectionLimit',rolconnlimit) FROM pg_roles WHERE rolname=current_user),
 'publicTables',(SELECT count(*) FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE'),
 'devices',(SELECT count(*) FROM tc_devices),'positions',(SELECT count(*) FROM tc_positions),'events',(SELECT count(*) FROM tc_events));
ROLLBACK;
'@
    $report.Database=(Native 'C:\Program Files\PostgreSQL\18\bin\psql.exe' @('-X','-q','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p','5434','-U','traccar_svc','-d','traccar_db','-c',$sql)) | ConvertFrom-Json
    $backup='C:\ProgramData\VALRYDE\backups\traccar-development-20261020-023108.dump'
    $hash=(Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash
    $toc=Native 'C:\Program Files\PostgreSQL\18\bin\pg_restore.exe' @('--list',$backup)
    $report.ExistingBackup=@{Path=$backup;Bytes=(Get-Item -LiteralPath $backup).Length;SHA256=$hash;MatchesHistoricalDigest=($hash -eq 'B30F053461245010D2ED0DFCF44D4740935C7A9B758D21E46394E15989DAEDC1');ArchiveListReadable=[bool]$toc;NewRestoreExecuted=$false}
    $installer=Join-Path $env:LOCALAPPDATA 'VALRYDE\staging\traccar-6.16.0\traccar-setup.exe'
    $report.StagedInstaller=@{Exists=(Test-Path -LiteralPath $installer)}
    if($report.StagedInstaller.Exists){$report.StagedInstaller.SHA256=(Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash}
    $report.SecretStoreAcl=(Get-Acl -LiteralPath 'C:\ProgramData\VALRYDE\secrets\development.dpapi').Access | Select-Object IdentityReference,FileSystemRights,AccessControlType,IsInherited
    $report.Outcome='READ_ONLY_CHECKS_COMPLETED'
} catch {
    $report.Outcome='READ_ONLY_CHECK_BLOCKED'
    # Do not serialize arbitrary native/XML/HTTP exception content.
    $report.ErrorType=$_.Exception.GetType().Name
} finally {
    $env:PGPASSWORD=$oldPassword; $env:PGCONNECT_TIMEOUT=$oldTimeout
    $report.ServicesAfter=Service-Snapshot
    $report.ServiceStateAndPidsUnchanged=(($report.ServicesBefore | ConvertTo-Json -Compress) -eq ($report.ServicesAfter | ConvertTo-Json -Compress))
    $report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $ReportPath -Encoding utf8
}
$report | ConvertTo-Json -Depth 8
if($report.Outcome -ne 'READ_ONLY_CHECKS_COMPLETED'){exit 1}
