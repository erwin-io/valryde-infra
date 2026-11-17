function Assert-NoReparseAncestor([string]$Path) {
    $cursor=[IO.Path]::GetFullPath($Path)
    while($cursor){
        $item=$null
        try {$item=Get-Item -LiteralPath $cursor -Force -ErrorAction Stop}
        catch [System.Management.Automation.ItemNotFoundException] { }
        if($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){
            throw 'Reparse-point installation or backup target refused'
        }
        $parent=Split-Path -Parent $cursor
        if($parent -eq $cursor){break}
        $cursor=$parent
    }
}

function Assert-FreshWindowsInstallation {
    param(
        [ValidateSet('PostgreSQL','Traccar')][string]$Stage,
        [string]$RuntimeRoot,
        [string]$PostgreSQLBin,
        [string]$TraccarRoot='C:\Program Files\Traccar'
    )
    # Fresh installs only. Run before reports, secrets, ACLs or native executables.
    $expected=@{
        RuntimeRoot='C:\ProgramData\VALRYDE'
        PostgreSQLBin='C:\Program Files\PostgreSQL\18\bin'
        TraccarRoot='C:\Program Files\Traccar'
    }
    foreach($name in $expected.Keys){
        $value=Get-Variable -Name $name -ValueOnly
        $resolved=[IO.Path]::GetFullPath($value).TrimEnd('\')
        if($resolved -ne $expected[$name]){throw "Unsupported Windows layout: $name; coordinated custom-layout review required"}
        Assert-NoReparseAncestor $resolved
    }
    Assert-NoReparseAncestor (Join-Path $RuntimeRoot 'TraccarPostgreSQL\data')
    Assert-NoReparseAncestor (Join-Path $RuntimeRoot 'secrets\development.dpapi')
    if($Stage -eq 'PostgreSQL'){
        foreach($path in @((Join-Path $RuntimeRoot 'TraccarPostgreSQL'),(Join-Path $RuntimeRoot 'secrets\development.dpapi'),$TraccarRoot)){
            if(Test-Path -LiteralPath $path){throw 'Existing or partial installation found; fresh bootstrap refused; preserve evidence and inspect manually'}
        }
        if(Get-Service -Name valryde-traccar-postgresql,traccar,valryde-traccar -ErrorAction SilentlyContinue){throw 'Existing dedicated service found; fresh bootstrap refused'}
    } else {
        if((Test-Path -LiteralPath $TraccarRoot) -or (Get-Service -Name traccar,valryde-traccar -ErrorAction SilentlyContinue)){
            throw 'Existing Traccar installation found; fresh bootstrap refused'
        }
        $service=Get-CimInstance Win32_Service -Filter "Name='valryde-traccar-postgresql'"
        $expectedExecutable='"'+(Join-Path $PostgreSQLBin 'pg_ctl.exe')+'"'
        $expectedData='-D "'+(Join-Path $RuntimeRoot 'TraccarPostgreSQL\data')+'"'
        if(-not $service -or $service.State -ne 'Running' -or
           $service.StartName -ne 'NT AUTHORITY\NetworkService' -or
           -not $service.PathName.StartsWith($expectedExecutable,[StringComparison]::OrdinalIgnoreCase) -or
           -not $service.PathName.Contains($expectedData)){
            throw 'Dedicated PostgreSQL prerequisite identity/path/state mismatch'
        }
    }
}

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
