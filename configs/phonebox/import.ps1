[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$RepositoryRoot,
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Continue'

Import-Module (Join-Path $RepositoryRoot 'modules/SetupHelpers.psm1') -Force

Write-SetupStep 'Preparing PhoneBox settings import'

$privateSourceRoot = Join-Path $RepositoryRoot 'private-configs/phonebox'
$publicSourceRoot = Join-Path $RepositoryRoot 'configs/phonebox'
$sourceRoot = if (Test-Path $privateSourceRoot) { $privateSourceRoot } else { $publicSourceRoot }
$sourceRoot = [System.IO.Path]::GetFullPath($sourceRoot)

if (-not (Test-Path $sourceRoot)) {
    Write-SetupWarning 'PhoneBox settings source directory not found.'
    return
}

$configSource = Join-Path $sourceRoot 'config.json'
if (-not (Test-Path $configSource)) {
    Write-SetupWarning "PhoneBox config.json not found in $sourceRoot. Export it first from the machine you are copying."
    return
}

$targetRoot = Join-Path $env:APPDATA 'PhoneBox'
$agentExe = Join-Path $env:LOCALAPPDATA 'PhoneBox\app\PhoneBoxAgent.exe'
$metaPath = Join-Path $sourceRoot '_install.txt'

if (Test-Path $metaPath) {
    $meta = @{}
    foreach ($line in Get-Content $metaPath) {
        if ($line -match '^\s*([^=]+)=(.*)$') { $meta[$Matches[1].Trim()] = $Matches[2].Trim() }
    }
    if ($meta.ContainsKey('version')) { Write-SetupInfo "Backup exported from PhoneBox $($meta['version'])." }
}

if (-not (Test-Path $agentExe)) {
    Write-SetupWarning "The PhoneBox agent is not installed at $agentExe."
    Write-SetupWarning 'PhoneBox has no Winget package: install it first (see configs/phonebox/README.md).'
    Write-SetupWarning 'The settings will still be restored so the agent picks them up on first run.'
}

# Same set the exporter writes. last-port and running-port are runtime state and
# are deliberately not restored: the agent picks its port and writes them again.
$filesToCopy = @()
foreach ($name in @('config.json', 'usb-phones.json', 'lan-cert.pfx')) {
    $candidate = Join-Path $sourceRoot $name
    if (Test-Path $candidate) {
        $filesToCopy += [pscustomobject]@{ Source = $candidate; Relative = $name }
    }
}

if ($DryRun) {
    Write-SetupWarning 'Dry run mode enabled: no PhoneBox files will be modified.'
    foreach ($file in $filesToCopy) {
        Write-SetupInfo "[DryRun] Would import PhoneBox file: $($file.Relative) -> $targetRoot"
    }
    Write-SetupWarning '[DryRun] Would stop and restart the running PhoneBox agent.'
    Write-SetupSuccess 'Dry run completed.'
    return
}

# The agent holds its settings in memory and writes them on exit, so importing
# while it runs would be overwritten a second later. Stop, write, start again.
$agentProcesses = @(Get-Process -Name 'PhoneBoxAgent' -ErrorAction SilentlyContinue)
$wasRunning = $agentProcesses.Count -gt 0
if ($wasRunning) {
    Write-SetupInfo 'Stopping the PhoneBox agent before restoring its settings...'
    $agentProcesses | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 800
}

$imported = 0
foreach ($file in $filesToCopy) {
    $destinationPath = Join-Path $targetRoot $file.Relative
    $destinationDirectory = Split-Path -Parent $destinationPath

    try {
        if (-not (Test-Path $destinationDirectory)) {
            New-Item -ItemType Directory -Path $destinationDirectory -Force | Out-Null
        }

        if (Test-Path $destinationPath) {
            $backupPath = "$destinationPath.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
            Copy-Item -Path $destinationPath -Destination $backupPath -Force
        }

        Copy-Item -Path $file.Source -Destination $destinationPath -Force
        Write-SetupInfo "Imported PhoneBox file: $($file.Relative)"
        $imported++
    }
    catch {
        Write-SetupWarning "Failed to import PhoneBox file '$($file.Relative)': $($_.Exception.Message)"
    }
}

if (Test-Path $agentExe) {
    try {
        Start-Process -FilePath $agentExe -WorkingDirectory (Split-Path -Parent $agentExe) -ErrorAction Stop | Out-Null
        Write-SetupSuccess 'PhoneBox agent restarted with the restored settings.'
    }
    catch {
        Write-SetupWarning "Could not restart PhoneBox: $($_.Exception.Message). Start it from the Start Menu."
    }
}
elseif ($wasRunning) {
    Write-SetupWarning 'Start PhoneBox manually so the restored settings take effect.'
}

Write-SetupSuccess "PhoneBox settings import completed ($imported files)."
