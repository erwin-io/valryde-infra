[CmdletBinding()]
param([ValidateSet('Status','Health','Start','Stop','Restart','Logs')][string]$Action='Health')
$ErrorActionPreference='Stop'
$names=@('valryde-traccar-postgresql','traccar')
$services=@(foreach($name in $names){Get-CimInstance Win32_Service -Filter ("Name='"+$name+"'")})
if($services.Count -ne 2 -or $services[0].PathName -notlike '*C:\ProgramData\VALRYDE\TraccarPostgreSQL\data*' -or $services[1].PathName -notlike '*C:\Program Files\Traccar*') {throw 'Dedicated service/path guard failed'}
if($Action -in @('Start','Stop','Restart')){
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    if(-not ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Administrator token required'}
    if($Action -ne 'Stop' -and (Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory).AvailableMBytes -lt 4096){throw '4096 MiB memory safety gate failed'}
}
switch($Action){
    'Start' {Start-Service $names[0]; Start-Service $names[1]}
    'Stop' {Stop-Service $names[1]; Stop-Service $names[0]}
    'Restart' {Stop-Service $names[1]; Restart-Service $names[0]; Start-Service $names[1]}
    'Logs' {Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager';StartTime=(Get-Date).AddHours(-2)} -ErrorAction SilentlyContinue | Where-Object Message -match 'VALRYDE|traccar' | Select-Object TimeCreated,Id,LevelDisplayName,Message}
}
if($Action -eq 'Health'){
    if(@($services | Where-Object State -ne 'Running').Count){throw 'Dedicated service stopped'}
    $listeners=@(Get-NetTCPConnection -State Listen | Where-Object LocalPort -in @(5434,8082,5055))
    foreach($port in @(5434,8082,5055)) {if(-not @($listeners | Where-Object LocalPort -eq $port).Count){throw "Missing listener $port"}}
    if(@($listeners | Where-Object LocalAddress -ne '127.0.0.1').Count){throw 'Unexpected non-loopback listener'}
    $api=Invoke-RestMethod 'http://127.0.0.1:8082/api/server' -TimeoutSec 5
    if($api.version -ne '6.16.0'){throw 'Unexpected Traccar version'}
    [pscustomobject]@{Outcome='BASIC_HEALTH_PASSED';Version=$api.version;Listeners=$listeners;AuthenticatedSQLAndSocket='SEPARATE_CHECK_REQUIRED'} | ConvertTo-Json -Depth 4
} elseif($Action -ne 'Logs') {Get-Service -Name $names}
