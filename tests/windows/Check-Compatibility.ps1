# Offline wrapper parameter/exit-code checks. Uses temporary stubs, never real installers.
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$map=Get-Content (Join-Path $root 'docs\deployment\evidence\RELOCATION_MAP.json') -Raw | ConvertFrom-Json
$count=0
foreach($entry in $map){
    if($entry.old -notlike '*.ps1'){continue}
    $tokens=$null;$errors=$null
    $old=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $entry.old),[ref]$tokens,[ref]$errors)
    $new=[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $root $entry.organized),[ref]$tokens,[ref]$errors)
    if($old.ParamBlock.Extent.Text.Replace("`r`n","`n") -ne $new.ParamBlock.Extent.Text.Replace("`r`n","`n")){throw ('Wrapper parameter contract differs: '+$entry.old)}
    $count++
}
$temporary=Join-Path ([IO.Path]::GetTempPath()) ('valryde-wrapper-test-'+[guid]::NewGuid().ToString('N'))
$target=Join-Path $temporary 'platforms\windows\install'
New-Item -ItemType Directory -Path $target -Force | Out-Null
New-Item -ItemType Directory -Path (Join-Path $temporary 'scripts') | Out-Null
Copy-Item -LiteralPath (Join-Path $root 'platforms\windows\install\Get-TraccarPackage.ps1') -Destination $target
$stub="param([string]`$StageDirectory)`nif (`$StageDirectory -ne 'OFFLINE_STUB') { exit 9 }; exit 7"
Set-Content -LiteralPath (Join-Path $temporary 'scripts\Get-TraccarPackage.ps1') -Value $stub
& powershell.exe -NoProfile -File (Join-Path $target 'Get-TraccarPackage.ps1') -StageDirectory OFFLINE_STUB
if($LASTEXITCODE -ne 7){throw 'Wrapper did not preserve parameters/exit7'}
# Retain only harmless temporary test stubs; no recursive computed-path deletion.
[pscustomobject]@{WrapperContractsMatched=$count;ExitCodePropagation='PASS (stub exit7)';TemporaryStub=$temporary;LiveInstallersExecuted=$false} | ConvertTo-Json
