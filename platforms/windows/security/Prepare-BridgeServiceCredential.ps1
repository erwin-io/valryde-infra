[CmdletBinding()]
param([switch]$Apply)
$ErrorActionPreference='Stop'
$identity=[Security.Principal.WindowsIdentity]::GetCurrent()
$privateRoot=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'VALRYDE\Bridge'
$target=Join-Path $privateRoot '.env.bridge.dpapi'
$plan=[ordered]@{
    Mode='PLAN_ONLY'; RuntimeIdentity=$identity.Name; Target=$target
    Format='Windows CurrentUser DPAPI encrypted UTF8 JSON; NOT a dotenv file'
    Keys=@('TRACCAR_EMAIL','TRACCAR_PASSWORD')
    Access=@($identity.Name,'NT AUTHORITY\SYSTEM')
    OwnerApprovalRequired=$true; CredentialValuesDisplayed=$false
    ExistingAccountsModified=$false; SourceWorkspaceFilesCreated=$false
}
# Planning reads no credential store and creates no directory or file.
if(-not $Apply){$plan | ConvertTo-Json -Depth 5; return}
# Execute only after explicit owner approval of this exact service-only delivery.
if($identity.Name -ne 'ERWIN\Erwin'){throw 'Approved bootstrap identity ERWIN\Erwin required'}
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
. (Join-Path $root 'scripts\Development-Common.ps1')
Assert-NoReparseAncestor $privateRoot
if(Test-Path -LiteralPath $privateRoot){throw 'Private Bridge directory exists; preserve it and review before provisioning'}
$privateDirectoryCreated=$false
try {
    # Establish private ACL before reading credentials or writing any secret.
    New-Item -ItemType Directory -Path $privateRoot | Out-Null
    $privateDirectoryCreated=$true
    $acl=New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true,$false)
    foreach($sid in @($identity.User.Value,'S-1-5-18')){
        $rule=New-Object Security.AccessControl.FileSystemAccessRule(
            (New-Object Security.Principal.SecurityIdentifier($sid)),
            'FullControl','ContainerInherit,ObjectInherit','None','Allow')
        $acl.AddAccessRule($rule)
    }
    Set-Acl -LiteralPath $privateRoot -AclObject $acl
    $actual=Get-Acl -LiteralPath $privateRoot
    $allowed=@($identity.User.Value,'S-1-5-18')
    if(-not $actual.AreAccessRulesProtected){throw 'Private ACL inheritance was not disabled'}
    foreach($entry in $actual.Access){
        $sid=$entry.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
        if($sid -notin $allowed -or $entry.AccessControlType -ne 'Allow'){throw 'Unexpected private ACL entry'}
    }
    Add-Type -AssemblyName System.Security
    $blob=[IO.File]::ReadAllBytes('C:\ProgramData\VALRYDE\secrets\development.dpapi')
    $plain=[Security.Cryptography.ProtectedData]::Unprotect($blob,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $bootstrap=[Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
    # Do not access administrative properties, serialize the bundle or authenticate as admin.
    $selected=[ordered]@{
        TRACCAR_EMAIL=[string]$bootstrap.TraccarServiceEmail
        TRACCAR_PASSWORD=[string]$bootstrap.TraccarServicePassword
    }
    if([string]::IsNullOrWhiteSpace($selected.TRACCAR_EMAIL) -or [string]::IsNullOrWhiteSpace($selected.TRACCAR_PASSWORD)){
        throw 'Service credential fields unavailable'
    }
    $json=[Text.Encoding]::UTF8.GetBytes(($selected | ConvertTo-Json -Compress))
    $encrypted=[Security.Cryptography.ProtectedData]::Protect($json,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $file=[IO.File]::Open($target,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {$file.Write($encrypted,0,$encrypted.Length)} finally {$file.Dispose()}
    # Explicit private file ACL also prevents later parent inheritance changes.
    $fileAcl=New-Object Security.AccessControl.FileSecurity
    $fileAcl.SetAccessRuleProtection($true,$false)
    foreach($sid in @($identity.User.Value,'S-1-5-18')){
        $fileAcl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule(
            (New-Object Security.Principal.SecurityIdentifier($sid)),'FullControl','Allow')))
    }
    Set-Acl -LiteralPath $target -AclObject $fileAcl
    $checkBytes=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($target),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $check=[Text.Encoding]::UTF8.GetString($checkBytes) | ConvertFrom-Json
    if(@($check.PSObject.Properties).Count -ne 2 -or $check.TRACCAR_EMAIL -cne $selected.TRACCAR_EMAIL -or
       $check.TRACCAR_PASSWORD -cne $selected.TRACCAR_PASSWORD){throw 'Service-only roundtrip validation failed'}
    $plan.Mode='SERVICE_ONLY_CREDENTIAL_PROVISIONED'
    $plan.AuthorizedDecryptionVerified=$true
    $plan.OwnerApprovalRequired=$false
    $plan | ConvertTo-Json -Depth 5
} catch {
    # Never emit native/JSON exception messages or secret-bearing variables.
    [pscustomobject]@{Mode='PROVISIONING_BLOCKED';ErrorType=$_.Exception.GetType().Name;
        PrivateDirectoryCreated=$privateDirectoryCreated;Target=$target;PartialStateRetained=$true} | ConvertTo-Json
    exit 1
} finally {
    if($plain){[Array]::Clear($plain,0,$plain.Length)}
    if($json){[Array]::Clear($json,0,$json.Length)}
    if($checkBytes){[Array]::Clear($checkBytes,0,$checkBytes.Length)}
    $bootstrap=$null; $selected=$null; $blob=$null; $encrypted=$null; $check=$null
}
