[CmdletBinding()]
param([string]$TraccarRoot='C:\Program Files\Traccar',[string]$RuntimeRoot=(Join-Path $env:ProgramData 'VALRYDE'))
$ErrorActionPreference='Stop'
$workspace=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
. (Join-Path $PSScriptRoot 'Development-Common.ps1')
$script:secretValues=@()
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Outcome='IN_PROGRESS';Reason='New restricted service needs writable override directory';Stages=@()}
$path=Join-Path $workspace 'docs\deployment\TRACCAR_RECOVERY.json'
try {
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    $report.Elevated=([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if(-not $report.Elevated){throw 'Administrator token required'}
    $service=Get-CimInstance Win32_Service -Filter "Name='traccar'"
    if(-not $service -or $service.PathName -notlike ('*'+$TraccarRoot+'*') -or $service.StartName -ne 'NT AUTHORITY\NetworkService'){throw 'New service identity/path guard failed'}
    if((Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes -lt 4096){throw '4096 MiB memory gate failed'}
    if($service.State -eq 'Running'){Stop-Service traccar}
    Protect-Directory (Join-Path $TraccarRoot 'override') $true
    $report.Stages += 'Created override folder with restricted new-service ACL; no root-wide write grant'
    Start-Service traccar
    $ready=$false
    for($n=0;$n -lt 45;$n++){
        try{$server=Invoke-RestMethod -Uri 'http://127.0.0.1:8082/api/server' -TimeoutSec 3;if($server.version){$ready=$true;break}}catch{}
        Start-Sleep -Seconds 2
    }
    if(-not $ready){throw 'Private API remains unavailable after bounded new-service retry'}
    $service=Get-CimInstance Win32_Service -Filter "Name='traccar'"
    $listeners=@(Get-NetTCPConnection -State Listen | Where-Object OwningProcess -eq $service.ProcessId | Select-Object LocalAddress,LocalPort,OwningProcess)
    if(@($listeners | Where-Object LocalAddress -ne '127.0.0.1').Count){Stop-Service traccar;throw 'Loopback policy violation; new service stopped'}
    Add-Type -AssemblyName System.Security
    $bytes=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes((Join-Path $RuntimeRoot 'secrets\development.dpapi')),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $secrets=[Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
    $script:secretValues=@($secrets.PgAdminPassword,$secrets.PgServicePassword,$secrets.TraccarAdminPassword,$secrets.TraccarServicePassword)
    $env:PGPASSWORD=$secrets.PgServicePassword
    try{$count=Native 'C:\Program Files\PostgreSQL\18\bin\psql.exe' @('-X','-A','-t','-h','127.0.0.1','-p','5434','-U','traccar_svc','-d','traccar_db','-c',"SELECT count(*) FROM information_schema.tables WHERE table_schema='public';")}
    finally{Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue}
    if([int]$count -lt 10){throw 'Dedicated schema not confirmed'}
    $report.Version=$server.version;$report.PublicSchemaTableCount=[int]$count
    $report.Service=$service | Select-Object Name,State,StartMode,StartName,PathName
    $report.Listeners=$listeners;$report.MemoryAvailableMiB=(Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes
    $report.Stages += 'API, exclusive loopback listeners and dedicated schema verified'
    $report.Outcome='TRACCAR_STARTED'
} catch {
    $message=$_.Exception.Message
    foreach($secret in $script:secretValues){if($secret){$message=$message.Replace($secret,'[REDACTED]')}}
    $report.Outcome='BLOCKED';$report.Error=$message
}
$report.Timestamp=(Get-Date).ToString('o')
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $path -Encoding utf8
if($report.Outcome -eq 'BLOCKED'){exit 1}
