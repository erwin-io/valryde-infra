[CmdletBinding()]
param(
    [int]$MinimumAvailableMiB = 4096,
    [int]$ExpectedDeploymentGiB = 17,
    [int]$MinimumRemainingDiskGiB = 20
)
$ErrorActionPreference = 'Stop'
# Read-only: never installs, changes authentication, closes apps or starts services.
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$elevated = ([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
$samples = @(1..3 | ForEach-Object {
    $m = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory
    [pscustomobject]@{
        AvailableMiB = $m.AvailableMBytes
        CommittedBytes = $m.CommittedBytes
        CommitLimitBytes = $m.CommitLimit
        CommitPercent = $m.PercentCommittedBytesInUse
        PageReadsPerSecond = $m.PageReadsPersec
    }
    if ($_ -lt 3) { Start-Sleep -Seconds 2 }
})
$disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
$freeGiB = [math]::Round($disk.FreeSpace / 1GB, 2)
$proposedData = 'C:\ProgramData\VALRYDE\TraccarPostgreSQL\data'
$existingData = @('C:\Program Files\PostgreSQL\16\data',
                  'C:\Program Files\PostgreSQL\18\data')
$listeners = @(Get-NetTCPConnection -State Listen | Where-Object {
    $_.LocalPort -in @(5434, 8082, 5055)
} | Select-Object LocalAddress, LocalPort, OwningProcess)
$serviceConflicts = @(Get-Service -Name 'valryde-traccar-postgresql', 'traccar',
    'valryde-traccar' -ErrorAction SilentlyContinue | Select-Object Name, Status)
$minimumSample = ($samples | Measure-Object AvailableMiB -Minimum).Minimum
$blockers = @()
if (-not $elevated) { $blockers += 'ADMINISTRATOR_TOKEN_REQUIRED' }
if ($minimumSample -lt $MinimumAvailableMiB) { $blockers += 'MEMORY_HEADROOM_BELOW_LOCAL_SAFETY_BUDGET' }
if (($freeGiB - $ExpectedDeploymentGiB) -lt $MinimumRemainingDiskGiB) {
    $blockers += 'DISK_RESERVE_INSUFFICIENT'
}
if ($listeners.Count) { $blockers += 'PROPOSED_PORT_CONFLICT' }
if ($serviceConflicts.Count) { $blockers += 'PROPOSED_SERVICE_NAME_EXISTS_REVIEW_REQUIRED' }
if (Test-Path -LiteralPath $proposedData) { $blockers += 'NEW_DATA_PATH_ALREADY_EXISTS_REVIEW_REQUIRED' }
if ([IO.Path]::GetFullPath($proposedData) -in $existingData) {
    $blockers += 'EXISTING_CLUSTER_PATH_REUSE_FORBIDDEN'
}
if (-not (Test-Path -LiteralPath 'C:\Program Files\PostgreSQL\18\bin\initdb.exe')) {
    $blockers += 'POSTGRESQL18_BINARIES_MISSING'
}
[pscustomobject]@{
    Timestamp = (Get-Date).ToString('o')
    HostLabel = $env:COMPUTERNAME
    WorkingDirectory = (Get-Location).Path
    Outcome = if ($blockers.Count) { 'BLOCKED' } else { 'PREFLIGHT_PASSED_ONLY' }
    Elevated = $elevated
    MemorySamples = $samples
    MinimumAvailableMiB = $MinimumAvailableMiB
    MemoryBudgetMeaning = 'Local operational safety budget; not a vendor minimum'
    FreeDiskGiB = $freeGiB
    ExpectedDeploymentGiB = $ExpectedDeploymentGiB
    ProjectedFreeDiskGiB = $freeGiB - $ExpectedDeploymentGiB
    MinimumRemainingDiskGiB = $MinimumRemainingDiskGiB
    ProposedDataDirectory = $proposedData
    ExistingDirectoriesRemainSeparate = $true
    PortConflicts = $listeners
    ServiceConflicts = $serviceConflicts
    Blockers = $blockers
    Note = 'Passing this check does not install or authorize changes to existing clusters.'
} | ConvertTo-Json -Depth 6
