[CmdletBinding()]
param(
    [string]$RuntimeRoot = (Join-Path $env:ProgramData 'VALRYDE'),
    [string]$PostgreSQLBin = 'C:\Program Files\PostgreSQL\18\bin'
)
$ErrorActionPreference = 'Stop'
$workspace = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
. (Join-Path $PSScriptRoot 'Development-Common.ps1')
Assert-FreshWindowsInstallation -Stage PostgreSQL -RuntimeRoot $RuntimeRoot -PostgreSQLBin $PostgreSQLBin
$reportPath = Join-Path $workspace 'docs\deployment\POSTGRESQL_INSTALLATION.json'
$report = [ordered]@{ Timestamp=(Get-Date).ToString('o'); Outcome='IN_PROGRESS'; Mode='DEVELOPMENT'; ExpectedInitialPhysicalDevices=2; Stages=@() }
$secretValues = @()
function Save-Report { $report.Timestamp=(Get-Date).ToString('o'); $report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $reportPath -Encoding utf8 }
function Native([string]$Exe, [string[]]$Arguments) {
    $quoted = @($Arguments | ForEach-Object {
        '"' + [regex]::Replace([regex]::Replace($_, '(\\*)"', '${1}${1}\"'), '(\\+)$', '${1}${1}') + '"'
    }) -join ' '
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName=$Exe; $info.Arguments=$quoted; $info.UseShellExecute=$false
    $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true; $info.CreateNoWindow=$true
    $process=New-Object Diagnostics.Process; $process.StartInfo=$info
    if(-not $process.Start()){throw 'Native process failed to start'}
    $out=$process.StandardOutput.ReadToEndAsync(); $err=$process.StandardError.ReadToEndAsync()
    $process.WaitForExit(); $message=$out.Result+"`n"+$err.Result
    foreach($secret in $script:secretValues){if($secret){$message=$message.Replace($secret,'[REDACTED]')}}
    if($process.ExitCode -ne 0){throw ('Native stage failed: '+[IO.Path]::GetFileName($Exe)+' exit '+$process.ExitCode+' '+$message.Substring(0,[math]::Min(1200,$message.Length)))}
    return $message.Trim()
}
function Protect-Directory([string]$Path,[bool]$ServiceAccess) {
    New-Item -ItemType Directory -Path $Path -Force | Out-Null
    $acl=New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true,$false)
    $sids=@('S-1-5-18','S-1-5-32-544',[Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    if($ServiceAccess){$sids += 'S-1-5-20'}
    foreach($sid in ($sids | Select-Object -Unique)) {
        $rule=New-Object Security.AccessControl.FileSystemAccessRule(
            (New-Object Security.Principal.SecurityIdentifier($sid)), 'FullControl', 'ContainerInherit,ObjectInherit','None','Allow')
        $acl.AddAccessRule($rule)
    }
    Set-Acl -LiteralPath $Path -AclObject $acl
}
function New-Secret { $bytes=New-Object byte[] 32; $rng=[Security.Cryptography.RandomNumberGenerator]::Create(); try{$rng.GetBytes($bytes)}finally{$rng.Dispose()}; [Convert]::ToBase64String($bytes) }
try {
    $preflight=(& (Join-Path $PSScriptRoot 'Test-DeploymentPreflight.ps1')) | ConvertFrom-Json
    $report.Elevated=$preflight.Elevated; $report.Preflight=$preflight
    if($preflight.Outcome -ne 'PREFLIGHT_PASSED_ONLY'){throw 'Preflight blocked; no bootstrap performed'}
    $data=Join-Path $RuntimeRoot 'TraccarPostgreSQL\data'
    $secretsDir=Join-Path $RuntimeRoot 'secrets'
    if(Test-Path -LiteralPath $data){throw 'Dedicated data directory already exists; refuse reset/reinitialization'}
    if(Test-Path -LiteralPath (Join-Path $secretsDir 'development.dpapi')){throw 'Private bootstrap record already exists; review before retry'}
    if((Native (Join-Path $PostgreSQLBin 'postgres.exe') @('--version')) -notmatch '^postgres \(PostgreSQL\) 18\.6(?:\s|$)'){throw 'Unexpected PostgreSQL binary version'}
    $report.Stages += 'Elevated token and full preflight verified'; Save-Report
    Protect-Directory $RuntimeRoot $false
    Protect-Directory $secretsDir $false
    $pgRoot=Join-Path $RuntimeRoot 'TraccarPostgreSQL'
    Protect-Directory $pgRoot $true
    $secrets=[ordered]@{ PgAdminUser='valryde_pg_admin'; PgAdminPassword=(New-Secret); PgServiceUser='traccar_svc'; PgServicePassword=(New-Secret); TraccarAdminEmail='local-admin@valryde.invalid'; TraccarAdminPassword=(New-Secret); TraccarServiceEmail='tracking-bridge@valryde.invalid'; TraccarServicePassword=(New-Secret) }
    $script:secretValues=@($secrets.PgAdminPassword,$secrets.PgServicePassword,$secrets.TraccarAdminPassword,$secrets.TraccarServicePassword)
    Add-Type -AssemblyName System.Security
    $json=$secrets | ConvertTo-Json
    $cipher=[Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($json),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    [IO.File]::WriteAllBytes((Join-Path $secretsDir 'development.dpapi'),$cipher)
    $pwfile=Join-Path $secretsDir 'bootstrap-password.txt'
    [IO.File]::WriteAllText($pwfile,$secrets.PgAdminPassword,[Text.Encoding]::ASCII)
    try {
        $null=Native (Join-Path $PostgreSQLBin 'initdb.exe') @('-D',$data,'-U',$secrets.PgAdminUser,'--encoding=UTF8','--auth-host=scram-sha-256','--auth-local=scram-sha-256',('--pwfile='+$pwfile))
    } finally { if(Test-Path -LiteralPath $pwfile){Remove-Item -LiteralPath $pwfile} }
    Protect-Directory $data $true
    $config=@'

# VALRYDE DEVELOPMENT, initial target two physical devices; no production sizing claim
listen_addresses = '127.0.0.1'
port = 5434
shared_buffers = '64MB'
max_connections = 20
work_mem = '4MB'
maintenance_work_mem = '32MB'
max_wal_size = '256MB'
min_wal_size = '32MB'
password_encryption = 'scram-sha-256'
logging_collector = on
log_directory = 'log'
log_filename = 'postgresql-%Y-%m-%d.log'
log_rotation_age = '1d'
log_statement = 'none'
'@
    Add-Content -LiteralPath (Join-Path $data 'postgresql.conf') -Value $config -Encoding utf8
    $hba=@'
host traccar_db traccar_svc 127.0.0.1/32 scram-sha-256
host all valryde_pg_admin 127.0.0.1/32 scram-sha-256
host all all 0.0.0.0/0 reject
host all all ::0/0 reject
'@
    Set-Content -LiteralPath (Join-Path $data 'pg_hba.conf') -Value $hba -Encoding ascii
    $backup=Join-Path $secretsDir 'initial-postgresql-config'
    New-Item -ItemType Directory -Path $backup | Out-Null
    Copy-Item -LiteralPath (Join-Path $data 'postgresql.conf'),(Join-Path $data 'pg_hba.conf') -Destination $backup
    $null=Native (Join-Path $PostgreSQLBin 'pg_ctl.exe') @('register','-N','valryde-traccar-postgresql','-D',$data,'-U','NT AUTHORITY\NetworkService','-S','auto','-w')
    $null=Native (Join-Path $env:SystemRoot 'System32\sc.exe') @('failure','valryde-traccar-postgresql','reset=','86400','actions=','restart/5000/restart/15000/restart/60000')
    Start-Service -Name valryde-traccar-postgresql
    (Get-Service valryde-traccar-postgresql).WaitForStatus('Running',[TimeSpan]::FromSeconds(30))
    $report.Stages += 'Dedicated cluster initialized and new NetworkService service running'; Save-Report
    $sqlPath=Join-Path $secretsDir 'bootstrap-role.sql'
    $sql="CREATE ROLE traccar_svc LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION CONNECTION LIMIT 5 PASSWORD '$($secrets.PgServicePassword)';`nCREATE DATABASE traccar_db OWNER traccar_svc;`nREVOKE ALL ON DATABASE traccar_db FROM PUBLIC;`n"
    Set-Content -LiteralPath $sqlPath -Value $sql -Encoding ascii
    $env:PGPASSWORD=$secrets.PgAdminPassword; $env:PGCONNECT_TIMEOUT='5'
    try { $null=Native (Join-Path $PostgreSQLBin 'psql.exe') @('-X','-q','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p','5434','-U',$secrets.PgAdminUser,'-d','postgres','-f',$sqlPath) }
    finally { Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue; if(Test-Path -LiteralPath $sqlPath){Remove-Item -LiteralPath $sqlPath} }
    Restart-Service -Name valryde-traccar-postgresql
    (Get-Service valryde-traccar-postgresql).WaitForStatus('Running',[TimeSpan]::FromSeconds(30))
    $env:PGPASSWORD=$secrets.PgServicePassword
    try { $connection=Native (Join-Path $PostgreSQLBin 'psql.exe') @('-X','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p','5434','-U','traccar_svc','-d','traccar_db','-c',"SELECT current_database(),current_user,inet_server_addr(),inet_server_port();") }
    finally { Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue }
    $listeners=@(Get-NetTCPConnection -State Listen | Where-Object LocalPort -eq 5434 | Select-Object LocalAddress,LocalPort,OwningProcess)
    if($listeners.Count -ne 1 -or $listeners[0].LocalAddress -ne '127.0.0.1'){throw 'Dedicated listener is not exclusively IPv4 loopback'}
    $report.Stages += 'Restricted role login and database existence verified after new-service restart'
    $report.ConnectionEvidence=$connection; $report.Listeners=$listeners
    $report.Service=Get-CimInstance Win32_Service -Filter "Name='valryde-traccar-postgresql'" | Select-Object Name,State,StartMode,StartName,PathName
    $report.PrivateSecretStore=Join-Path $secretsDir 'development.dpapi'
    $report.FreeMemoryMiB=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes
    $report.Outcome='POSTGRESQL_READY'; Save-Report
} catch {
    $message=$_.Exception.Message
    foreach($secret in $script:secretValues){if($secret){$message=$message.Replace($secret,'[REDACTED]')}}
    $report.Outcome='BLOCKED'; $report.Error=$message; Save-Report
    exit 1
}
