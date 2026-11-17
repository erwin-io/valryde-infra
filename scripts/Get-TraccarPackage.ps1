[CmdletBinding()]
param([string]$StageDirectory = (Join-Path $env:LOCALAPPDATA 'VALRYDE\staging\traccar-6.16.0'))
$ErrorActionPreference = 'Stop'
# Download/verify/extract only. Never executes the installer or changes services.
$expected = 'c7b3a495767fe027dcaaf50133eade6565e63070fb2c139420a99543c3f41c95'
$release = Invoke-RestMethod 'https://api.github.com/repos/traccar/traccar/releases/tags/v6.16.0'
$asset = $release.assets | Where-Object name -eq 'traccar-windows-64-6.16.0.zip'
if ($asset.digest -ne ('sha256:' + $expected)) { throw 'Release digest differs from reviewed package.' }
$url = 'https://github.com/traccar/traccar/releases/download/v6.16.0/traccar-windows-64-6.16.0.zip'
if ($asset.browser_download_url -ne $url) { throw 'Unexpected official asset URL.' }
New-Item -ItemType Directory -Path $StageDirectory -Force | Out-Null
$package = Join-Path $StageDirectory $asset.name
if (-not (Test-Path -LiteralPath $package)) { Invoke-WebRequest -Uri $url -OutFile $package }
$hash = (Get-FileHash -LiteralPath $package -Algorithm SHA256).Hash.ToLowerInvariant()
if ($hash -ne $expected) { throw 'Package digest mismatch; preserve file for diagnosis, do not execute.' }
$installer = Join-Path $StageDirectory 'traccar-setup.exe'
if (-not (Test-Path -LiteralPath $installer)) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($package)
    try {
        [IO.Compression.ZipFileExtensions]::ExtractToFile(
            $archive.GetEntry('traccar-setup.exe'), $installer, $false)
    } finally { $archive.Dispose() }
}
$installerHash = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
if ($installerHash -ne '23092f77462a3f0dedacb8923ba2210158bfe3d6629b67403584822c026f4cf9') {
    throw 'Extracted installer differs from reviewed package contents.'
}
[pscustomobject]@{
    Version = '6.16.0'
    Package = $package
    Bytes = (Get-Item -LiteralPath $package).Length
    PackageSHA256 = $hash
    OfficialDigestMatched = $true
    InstallerSHA256 = $installerHash
    AuthenticodeStatus = [string](Get-AuthenticodeSignature -LiteralPath $installer).Status
    TrustEvidence = 'GitHub official release asset SHA-256; not an Authenticode publisher signature'
    Installed = $false
} | ConvertTo-Json -Depth 4
