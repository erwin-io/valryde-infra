[CmdletBinding()]
param([switch]$RestorePreviousMetadata)
$ErrorActionPreference='Stop'
$workspace=Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $workspace
$reportPath=Join-Path $workspace 'docs\deployment\SERVICE_METADATA.json'
$backupPath=Join-Path $workspace 'docs\deployment\SERVICE_METADATA_BEFORE.json'
$settings=@(
    [pscustomobject]@{
        Name='valryde-traccar-postgresql'
        ExpectedPathFragment='VALRYDE\TraccarPostgreSQL\data'
        DisplayName='VALRYDE Traccar - PostgreSQL 18 (Development)'
        Description='Dedicated PostgreSQL database for VALRYDE Traccar development/testing. Database: traccar_db; local-only connection: 127.0.0.1:5434. Required by the Traccar server. Separate from the VALRYDE application database. Not a production service.'
    },
    [pscustomobject]@{
        Name='traccar'
        ExpectedPathFragment='C:\Program Files\Traccar'
        DisplayName='VALRYDE Traccar - Server (Development)'
        Description='VALRYDE GPS tracking server for local development/testing. UI/API: http://127.0.0.1:8082; synthetic OsmAnd receiver: 127.0.0.1:5055. Depends on the dedicated local Traccar PostgreSQL service. No production fleet or public traffic.'
    }
)
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Outcome='IN_PROGRESS';RestartRequested=$false;InternalServiceNamesChanged=$false}
try {
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    $report.Elevated=([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if(-not $report.Elevated){throw 'Administrator token required for service metadata'}
    $before=@(foreach($setting in $settings){
        $service=Get-CimInstance Win32_Service -Filter ("Name='"+$setting.Name+"'")
        if(-not $service -or $service.PathName -notlike ('*'+$setting.ExpectedPathFragment+'*')){throw 'Dedicated service path guard failed'}
        $service | Select-Object Name,DisplayName,Description,State,StartMode,StartName,ProcessId,PathName
    })
    if(-not (Test-Path -LiteralPath $backupPath)){
        $before | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $backupPath -Encoding utf8
    }
    if($RestorePreviousMetadata){
        $previous=Get-Content -LiteralPath $backupPath -Raw | ConvertFrom-Json
        foreach($setting in $settings){
            $old=$previous | Where-Object Name -eq $setting.Name
            if(-not $old){throw 'Original metadata missing; do not guess rollback values'}
            Set-Service -Name $setting.Name -DisplayName $old.DisplayName -Description ([string]$old.Description)
        }
    } else {
        foreach($setting in $settings){
            Set-Service -Name $setting.Name -DisplayName $setting.DisplayName -Description $setting.Description
        }
    }
    $after=@(foreach($setting in $settings){
        Get-CimInstance Win32_Service -Filter ("Name='"+$setting.Name+"'") |
            Select-Object Name,DisplayName,Description,State,StartMode,StartName,ProcessId,PathName
    })
    foreach($old in $before){
        $new=$after | Where-Object Name -eq $old.Name
        foreach($property in @('State','StartMode','StartName','ProcessId','PathName')){
            if($old.$property -ne $new.$property){throw ('Unexpected runtime configuration/state change: '+$old.Name+' / '+$property)}
        }
    }
    if(-not $RestorePreviousMetadata){
        foreach($setting in $settings){
            $new=$after | Where-Object Name -eq $setting.Name
            if($new.DisplayName -ne $setting.DisplayName -or $new.Description -ne $setting.Description){throw 'Metadata readback mismatch'}
        }
    }
    $report.Before=$before;$report.After=$after
    $report.Operation=if($RestorePreviousMetadata){'Restore metadata only'}else{'Set display names and descriptions only'}
    $report.Outcome='VERIFIED'
} catch {
    $report.Outcome='FAILED';$report.Error=$_.Exception.Message
}
$report.Timestamp=(Get-Date).ToString('o')
$report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $reportPath -Encoding utf8
if($report.Outcome -ne 'VERIFIED'){exit 1}
