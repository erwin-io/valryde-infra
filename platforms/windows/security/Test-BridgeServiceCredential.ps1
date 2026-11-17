[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$ReportPath)
$ErrorActionPreference='Stop'
if(Test-Path -LiteralPath $ReportPath){throw 'Evidence path already exists'}
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
. (Join-Path $root 'scripts\Development-Common.ps1')
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$directory=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'VALRYDE\Bridge'
$target=Join-Path $directory '.env.bridge.dpapi'
$allowed=@($identity.User.Value,'S-1-5-18')
$report=[ordered]@{Timestamp=(Get-Date).ToString('o');Identity=$identity.Name;SID=$identity.User.Value;
    Artifact=$target;ProtectionScope='CurrentUser';Acl=@();ReparseProtection='NOT_VERIFIED';
    WrongIdentityExecution='NOT_RUN: no other identity/session provisioned; no impersonation or account creation';
    SameUserSandbox=$false;AccountsChanged=$false}
try {
    if($identity.Name -ne 'ERWIN\Erwin'){throw 'Authorized identity mismatch'}
    Assert-NoReparseAncestor $target
    $report.ReparseProtection='PASS: file/directory/all ancestors inspected'
    foreach($path in @($directory,$target)){
        $acl=Get-Acl -LiteralPath $path
        $entries=@($acl.Access | ForEach-Object {
            [pscustomobject]@{SID=$_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value;
                Rights=$_.FileSystemRights.ToString();Type=$_.AccessControlType.ToString();Inherited=$_.IsInherited}
        })
        if(-not $acl.AreAccessRulesProtected -or $entries.Count -ne 2){throw 'Unexpected inheritance or ACL count'}
        foreach($entry in $entries){
            if($entry.SID -notin $allowed -or $entry.Type -ne 'Allow' -or $entry.Rights -ne 'FullControl' -or $entry.Inherited){throw 'Unexpected private ACL grant'}
        }
        if(@($entries.SID | Select-Object -Unique).Count -ne 2){throw 'Expected two distinct principals'}
        $report.Acl+=@{Path=$path;Owner=$acl.Owner;InheritanceProtected=$acl.AreAccessRulesProtected;Entries=$entries}
    }
    $report.UnrelatedUserDaclGrants='NONE: only execution SID and SYSTEM; no Users/Everyone/Administrators grants'
    Add-Type -AssemblyName System.Security
    $bytes=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($target),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $service=[Text.Encoding]::UTF8.GetString($bytes) | ConvertFrom-Json
    $keys=@($service.PSObject.Properties.Name | Sort-Object)
    if(($keys -join ',') -ne 'TRACCAR_EMAIL,TRACCAR_PASSWORD' -or
       [string]::IsNullOrWhiteSpace($service.TRACCAR_EMAIL) -or [string]::IsNullOrWhiteSpace($service.TRACCAR_PASSWORD)){
        throw 'Unexpected service-only credential fields'
    }
    $report.Keys=$keys
    $report.AuthorizedDecryption='PASS'
    $report.Outcome='PROVISIONED_AND_AUTHORIZED_DECRYPTION_VERIFIED'
} catch {
    $report.Outcome='BLOCKED';$report.ErrorType=$_.Exception.GetType().Name
} finally {
    if($bytes){[Array]::Clear($bytes,0,$bytes.Length)}
    $service=$null
    $report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $ReportPath -Encoding utf8
}
$report | ConvertTo-Json -Depth 7
if($report.Outcome -eq 'BLOCKED'){exit 1}
