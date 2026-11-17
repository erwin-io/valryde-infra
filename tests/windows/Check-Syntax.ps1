$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$files=@(Get-ChildItem (Join-Path $root 'scripts'),(Join-Path $root 'platforms\windows') -Recurse -Filter *.ps1)
$failures=@()
foreach($file in $files){
    $tokens=$null;$errors=$null
    $null=[System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    $failures+=@($errors | ForEach-Object {$file.Name+': '+$_.Message})
}
[pscustomobject]@{Files=$files.Count;Errors=$failures} | ConvertTo-Json -Depth 4
if($failures.Count){exit 1}
