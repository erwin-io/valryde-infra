[CmdletBinding()]
param([ValidateRange(1,65535)][int]$WebPort = 8082)

$ok = $true
foreach ($name in @('traccar', 'valryde-traccar-postgresql')) {
    try {
        $status = (Get-Service -Name $name -ErrorAction Stop).Status
        Write-Output ('{0}: {1}' -f $name, $status)
        if ($status -ne 'Running') { $ok = $false }
    } catch {
        Write-Output ('{0}: Unavailable' -f $name)
        $ok = $false
    }
}

$response = $null
$reader = $null
try {
    $request = [System.Net.HttpWebRequest][System.Net.WebRequest]::Create("http://127.0.0.1:$WebPort/api/server")
    $request.Method = 'GET'
    $request.Accept = 'application/json'
    $request.Proxy = $null
    $request.AllowAutoRedirect = $false
    $request.Timeout = 5000
    $request.ReadWriteTimeout = 5000
    $response = $request.GetResponse()
    if ([int]$response.StatusCode -ne 200) { throw 'Unexpected HTTP status' }
    $reader = [System.IO.StreamReader]::new($response.GetResponseStream())
    $buffer = New-Object char[] 65537
    $count = $reader.ReadBlock($buffer, 0, $buffer.Length)
    if ($count -lt 1 -or $count -ge $buffer.Length) { throw 'Unexpected response length' }
    $body = ConvertFrom-Json -InputObject (-join $buffer[0..($count - 1)]) -ErrorAction Stop
    $version = [string]$body.version
    if ($version -cnotmatch '^[0-9]+\.[0-9]+(?:\.[0-9]+)?(?:[-+][A-Za-z0-9.-]{1,32})?$') { throw 'Unexpected version' }
    Write-Output ('traccar web: Healthy (version {0})' -f $version)
} catch {
    Write-Output 'traccar web: Unhealthy'
    $ok = $false
} finally {
    if ($null -ne $reader) { $reader.Dispose() }
    if ($null -ne $response) { $response.Dispose() }
}
if (-not $ok) { exit 1 }
exit 0
