[CmdletBinding()]
param(
    [string]$RuntimeRoot=(Join-Path $env:ProgramData 'VALRYDE'),
    [string]$PostgreSQLBin='C:\Program Files\PostgreSQL\18\bin',
    [string]$PythonExecutable='python.exe'
)
$ErrorActionPreference='Stop'
$workspace=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
. (Join-Path $PSScriptRoot 'Development-Common.ps1')
$script:secretValues=@()
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Outcome='IN_PROGRESS';Mode='DEVELOPMENT';Stages=@()}
$reportPath=Join-Path $workspace 'docs\deployment\RECOVERY_VERIFICATION.json'
function Save-Report {$report.Timestamp=(Get-Date).ToString('o');$report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding utf8}
try {
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    $report.Elevated=([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if(-not $report.Elevated){throw 'Administrator token required'}
    # Resolve the validation runtime before backup, restore or service changes.
    $python=Get-Command -Name $PythonExecutable -CommandType Application -ErrorAction Stop | Select-Object -First 1 -ExpandProperty Source
    if((Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes -lt 4096){throw 'Memory startup safety budget not met'}
    $pg=Get-CimInstance Win32_Service -Filter "Name='valryde-traccar-postgresql'"
    $tc=Get-CimInstance Win32_Service -Filter "Name='traccar'"
    if($pg.PathName -notlike ('*'+(Join-Path $RuntimeRoot 'TraccarPostgreSQL\data')+'*') -or $tc.PathName -notlike '*C:\Program Files\Traccar*'){throw 'New-service identity/path guard failed'}
    Add-Type -AssemblyName System.Security
    $plain=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes((Join-Path $RuntimeRoot 'secrets\development.dpapi')),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $secrets=[Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
    $script:secretValues=@($secrets.PgAdminPassword,$secrets.PgServicePassword,$secrets.TraccarAdminPassword,$secrets.TraccarServicePassword)
    $env:PGCONNECT_TIMEOUT='5';$env:PGPASSWORD=$secrets.PgAdminPassword
    $base=@('-X','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p','5434','-U','valryde_pg_admin')
    $query="SELECT count(*) FROM tc_positions WHERE deviceid IN (SELECT id FROM tc_devices WHERE uniqueid IN ('VALRYDE-SIM-0001','VALRYDE-SIM-0002'));"
    $sourceCount=[int](Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','traccar_db','-c',$query)))
    if($sourceCount -lt 4){throw 'Expected synthetic source positions not found'}
    $backupDir=Join-Path $RuntimeRoot 'backups'
    Protect-Directory $backupDir $false
    $backup=Join-Path $backupDir ('traccar-development-'+(Get-Date -Format 'yyyyMMdd-HHmmss')+'.dump')
    $null=Native (Join-Path $PostgreSQLBin 'pg_dump.exe') @('-h','127.0.0.1','-p','5434','-U','valryde_pg_admin','-d','traccar_db','-Fc','-f',$backup)
    $toc=Native (Join-Path $PostgreSQLBin 'pg_restore.exe') @('--list',$backup)
    if(-not $toc){throw 'Backup archive TOC unavailable'}
    $report.Backup=[ordered]@{Path=$backup;Bytes=(Get-Item -LiteralPath $backup).Length;SHA256=(Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash;LocalProtectedOnly=$true;OffHostCopy='NOT_CONFIGURED'}
    $report.Stages += 'Protected custom-format backup and archive TOC verified';Save-Report
    $exists=Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','postgres','-c',"SELECT count(*) FROM pg_database WHERE datname='traccar_restore_check';"))
    if([int]$exists -ne 0){throw 'Restore-check DB already exists; do not overwrite or drop it'}
    $null=Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','postgres','-c','CREATE DATABASE traccar_restore_check OWNER traccar_svc;'))
    $null=Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','postgres','-c','REVOKE ALL ON DATABASE traccar_restore_check FROM PUBLIC;'))
    $null=Native (Join-Path $PostgreSQLBin 'pg_restore.exe') @('-h','127.0.0.1','-p','5434','-U','valryde_pg_admin','-d','traccar_restore_check','--no-owner','--no-privileges','--role=traccar_svc','--single-transaction',$backup)
    $restoredCount=[int](Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','traccar_restore_check','-c',$query)))
    if($restoredCount -ne $sourceCount){throw 'Restored synthetic count differs from source snapshot'}
    $report.Restore=[ordered]@{Database='traccar_restore_check';SyntheticSourcePositions=$sourceCount;SyntheticRestoredPositions=$restoredCount;Result='PASS';DatabaseRetained=$true;OriginalDatabaseOverwritten=$false}
    $report.Stages += 'Backup restored into separate new-cluster DB; synthetic counts match';Save-Report
    Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue
    Stop-Service traccar
    Restart-Service valryde-traccar-postgresql
    (Get-Service valryde-traccar-postgresql).WaitForStatus('Running',[TimeSpan]::FromSeconds(30))
    if((Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes -lt 4096){throw 'Memory startup safety budget failed after controlled PG restart; leave new Traccar stopped'}
    Start-Service traccar
    $ready=$false
    for($n=0;$n -lt 45;$n++){
        try{$server=Invoke-RestMethod 'http://127.0.0.1:8082/api/server' -TimeoutSec 3;if($server.version){$ready=$true;break}}catch{}
        Start-Sleep -Seconds 2
    }
    if(-not $ready){throw 'Traccar did not recover after controlled new-service restart'}
    $report.Stages += 'Only new PG and Traccar services restarted in dependency order; API recovered';Save-Report
    $null=Native $python @((Join-Path $PSScriptRoot 'Test-TraccarDevelopment.py'),'--phase','after-restart')
    $report.SimulatorAfterRestart=Get-Content -LiteralPath (Join-Path $workspace 'docs\deployment\TRACCAR_SIMULATOR_after_restart.json') -Raw | ConvertFrom-Json
    if($report.SimulatorAfterRestart.outcome -ne 'RESTART_SIMULATOR_VERIFIED'){throw 'Post-restart synthetic REST/socket verification failed'}
    $env:PGPASSWORD=$secrets.PgAdminPassword
    $report.SyntheticPositionsAfterRestart=[int](Native (Join-Path $PostgreSQLBin 'psql.exe') ($base+@('-d','traccar_db','-c',$query)))
    $report.Services=@(Get-CimInstance Win32_Service | Where-Object {$_.Name -in @('traccar','valryde-traccar-postgresql')} | Select-Object Name,State,StartMode,StartName)
    $report.Listeners=@(Get-NetTCPConnection -State Listen | Where-Object {$_.LocalPort -in @(5434,8082,5055)} | Select-Object LocalAddress,LocalPort,OwningProcess)
    if(@($report.Listeners | Where-Object LocalAddress -ne '127.0.0.1').Count){throw 'Local-only listener verification failed'}
    $report.MemoryAvailableMiB=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes
    $report.Stages += 'Persisted users/devices/positions, fresh REST session, socket and new synthetic fixes verified after restart'
    $report.Outcome='RECOVERY_VERIFIED';Save-Report
} catch {
    $message=$_.Exception.Message
    foreach($secret in $script:secretValues){if($secret){$message=$message.Replace($secret,'[REDACTED]')}}
    $report.Outcome='BLOCKED';$report.Error=$message;Save-Report
    exit 1
} finally {Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue}
