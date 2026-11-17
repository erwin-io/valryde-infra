[CmdletBinding()]
param(
    [string]$RuntimeRoot=(Join-Path $env:ProgramData 'VALRYDE'),
    [string]$TraccarRoot='C:\Program Files\Traccar',
    [string]$Installer=(Join-Path $env:LOCALAPPDATA 'VALRYDE\staging\traccar-6.16.0\traccar-setup.exe'),
    [string]$PostgreSQLBin='C:\Program Files\PostgreSQL\18\bin'
)
$ErrorActionPreference='Stop'
$workspace=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
. (Join-Path $PSScriptRoot 'Development-Common.ps1')
Assert-FreshWindowsInstallation -Stage Traccar -RuntimeRoot $RuntimeRoot -PostgreSQLBin $PostgreSQLBin -TraccarRoot $TraccarRoot
$script:secretValues=@()
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Outcome='IN_PROGRESS';Mode='DEVELOPMENT';ExpectedInitialPhysicalDevices=2;Stages=@()}
$reportPath=Join-Path $workspace 'docs\deployment\TRACCAR_INSTALLATION.json'
function Save-Report { $report.Timestamp=(Get-Date).ToString('o'); $report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $reportPath -Encoding utf8 }
function Assert-Resources {
    if((Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes -lt 4096){throw '4096 MiB memory safety gate failed; stop this new-service stage'}
    if((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace -lt 22GB){throw 'Disk safety reserve insufficient'}
}
try {
    $id=[Security.Principal.WindowsIdentity]::GetCurrent()
    $report.Elevated=([Security.Principal.WindowsPrincipal]::new($id)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if(-not $report.Elevated){throw 'Administrator token required'}
    Assert-Resources
    if(Test-Path -LiteralPath $TraccarRoot){throw 'Traccar path already exists; do not overwrite'}
    if(Get-Service -Name traccar -ErrorAction SilentlyContinue){throw 'Existing Traccar service found; preserve it'}
    if((Get-Service valryde-traccar-postgresql).Status -ne 'Running'){throw 'Dedicated PostgreSQL prerequisite is not running'}
    if(@(Get-NetTCPConnection -State Listen | Where-Object {$_.LocalPort -in @(8082,5055)}).Count){throw 'Traccar local port conflict'}
    $digest=(Get-FileHash -LiteralPath $Installer -Algorithm SHA256).Hash.ToLowerInvariant()
    if($digest -ne '23092f77462a3f0dedacb8923ba2210158bfe3d6629b67403584822c026f4cf9'){throw 'Reviewed installer digest mismatch'}
    $secretsDir=Join-Path $RuntimeRoot 'secrets'
    Add-Type -AssemblyName System.Security
    $cipher=[IO.File]::ReadAllBytes((Join-Path $secretsDir 'development.dpapi'))
    $plain=[Security.Cryptography.ProtectedData]::Unprotect($cipher,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $secrets=[Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
    $script:secretValues=@($secrets.PgAdminPassword,$secrets.PgServicePassword,$secrets.TraccarAdminPassword,$secrets.TraccarServicePassword)
    $report.MemoryBeforeMiB=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes
    $report.Stages += 'Elevated token, memory, disk, new service/path, package integrity verified'; Save-Report
    $null=Native $Installer @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/SP-',('/DIR='+$TraccarRoot),('/LOG='+(Join-Path $secretsDir 'traccar-installer.log')))
    $service=Get-CimInstance Win32_Service -Filter "Name='traccar'"
    if(-not $service -or $service.PathName -notlike ('*'+$TraccarRoot+'*')){throw 'Installer service/path verification failed'}
    if($service.State -eq 'Running'){
        Stop-Service traccar
        $report.Stages += 'Installer unexpectedly started new service; immediately stopped it before configuration'
    }
    $report.Stages += 'Official Traccar distribution installed and new service registered'; Save-Report
    $java=Join-Path $TraccarRoot 'jre\bin\java.exe'
    $report.BundledJava=(Native $java @('-version'))
    $driver=@(Get-ChildItem -LiteralPath (Join-Path $TraccarRoot 'lib') -Filter '*postgresql*.jar' -File)
    if($driver.Count -ne 1){throw 'Packaged PostgreSQL JDBC driver not unambiguously found'}
    $report.JDBCDriverJar=$driver[0].Name
    $configPath=Join-Path $TraccarRoot 'conf\traccar.xml'
    Copy-Item -LiteralPath $configPath -Destination (Join-Path $secretsDir 'traccar-original.xml')
    $pass=[Security.SecurityElement]::Escape($secrets.PgServicePassword)
    $xml=@"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">
<properties>
  <entry key="database.driver">org.postgresql.Driver</entry>
  <entry key="database.url">jdbc:postgresql://127.0.0.1:5434/traccar_db?sslmode=disable</entry>
  <entry key="database.user">traccar_svc</entry>
  <entry key="database.password">$pass</entry>
  <entry key="database.maxPoolSize">3</entry>
  <entry key="web.address">127.0.0.1</entry>
  <entry key="web.port">8082</entry>
  <entry key="protocols.enable">osmand</entry>
  <entry key="osmand.address">127.0.0.1</entry>
  <entry key="osmand.port">5055</entry>
  <entry key="server.nettyBossThreads">1</entry>
  <entry key="server.nettyThreads">2</entry>
  <entry key="server.statistics"></entry>
</properties>
"@
    [IO.File]::WriteAllText($configPath,$xml,(New-Object Text.UTF8Encoding($false)))
    foreach($dir in @('logs','data','override')){Protect-Directory (Join-Path $TraccarRoot $dir) $true}
    $acl=New-Object Security.AccessControl.FileSecurity
    $acl.SetAccessRuleProtection($true,$false)
    foreach($sid in @('S-1-5-18','S-1-5-32-544',$id.User.Value)){
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier($sid)),'FullControl','Allow')))
    }
    $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object Security.Principal.SecurityIdentifier('S-1-5-20')),'ReadAndExecute','Allow')))
    Set-Acl -LiteralPath $configPath -AclObject $acl
    Copy-Item -LiteralPath $configPath -Destination (Join-Path $secretsDir 'traccar-configured.xml')
    $command='"'+$java+'" -Xms64m -Xmx512m -XX:ActiveProcessorCount=2 -XX:+ExitOnOutOfMemoryError -Duser.dir="'+$TraccarRoot+'" -jar "'+(Join-Path $TraccarRoot 'tracker-server.jar')+'" --service "'+$configPath+'"'
    $sc=Join-Path $env:SystemRoot 'System32\sc.exe'
    $null=Native $sc @('config','traccar','binPath=',$command,'obj=','NT AUTHORITY\NetworkService','start=','auto','depend=','valryde-traccar-postgresql')
    $null=Native $sc @('failure','traccar','reset=','86400','actions=','restart/5000/restart/15000/restart/60000')
    & (Join-Path $PSScriptRoot 'Set-DevelopmentServiceMetadata.ps1')
    $metadata=Get-Content -LiteralPath (Join-Path $workspace 'docs\deployment\SERVICE_METADATA.json') -Raw | ConvertFrom-Json
    if($metadata.Outcome -ne 'VERIFIED'){throw 'Service display-name/description configuration failed'}
    $report.Stages += 'Protected JDBC configured, only loopback web/OsmAnd enabled, capped JVM and new-service dependency set'; Save-Report
    Assert-Resources
    Start-Service traccar
    (Get-Service traccar).WaitForStatus('Running',[TimeSpan]::FromSeconds(30))
    $ready=$false
    for($attempt=0;$attempt -lt 60;$attempt++){
        try{$server=Invoke-RestMethod -Uri 'http://127.0.0.1:8082/api/server' -TimeoutSec 3; if($server.version){$ready=$true;break}}catch{}
        Start-Sleep -Seconds 2
    }
    if(-not $ready){throw 'Traccar private API did not become ready within bounded wait'}
    $service=Get-CimInstance Win32_Service -Filter "Name='traccar'"
    $listeners=@(Get-NetTCPConnection -State Listen | Where-Object OwningProcess -eq $service.ProcessId | Select-Object LocalAddress,LocalPort,OwningProcess)
    if(@($listeners | Where-Object LocalAddress -ne '127.0.0.1').Count){Stop-Service traccar;throw 'New Traccar listener exposure violated loopback policy; stopped only new service'}
    $env:PGPASSWORD=$secrets.PgServicePassword; $env:PGCONNECT_TIMEOUT='5'
    try{$schema=Native (Join-Path $PostgreSQLBin 'psql.exe') @('-X','-A','-t','-h','127.0.0.1','-p','5434','-U','traccar_svc','-d','traccar_db','-c',"SELECT count(*) FROM information_schema.tables WHERE table_schema='public';")}
    finally{Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue}
    if([int]$schema -lt 10){throw 'Traccar database schema initialization not confirmed'}
    $report.Version=$server.version; $report.Service=$service | Select-Object Name,State,StartMode,StartName,PathName
    $report.Listeners=$listeners; $report.PublicSchemaTableCount=[int]$schema
    $report.MemoryAfterMiB=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes
    $report.Stages += 'Private API and dedicated PostgreSQL schema initialization verified'
    $report.Outcome='TRACCAR_STARTED'; Save-Report
} catch {
    $message=$_.Exception.Message
    foreach($secret in $script:secretValues){if($secret){$message=$message.Replace($secret,'[REDACTED]')}}
    $report.Outcome='BLOCKED';$report.Error=$message;Save-Report
    exit 1
}
