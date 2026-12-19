#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Capture Windows security settings before PSI compatibility troubleshooting.
.DESCRIPTION
    Audit-only by default. The optional, explicitly confirmed troubleshooting
    mode temporarily pauses Microsoft Defender real-time scanning only.
    It does not disable the firewall, UAC, SmartScreen, exploit protection,
    Tamper Protection, VBS, HVCI, Credential Guard, or virtualization features.
    Independent community utility; not affiliated with PSI.
.EXAMPLE
    .\Make-SystemPSIReady.ps1
.EXAMPLE
    .\Make-SystemPSIReady.ps1 -TemporarilyPauseRealtimeScanning
.NOTES
    Run both this script and Restore-SystemSecurity.ps1 using the same elevated
    Windows account. Keep the local snapshot private. Do not commit it to Git.
#>
[CmdletBinding()]
param(
    [switch]$TemporarilyPauseRealtimeScanning
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

$root = Join-Path $env:LOCALAPPDATA 'PSIExamReadiness'
$pending = Join-Path $root 'Pending'
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runId = [guid]::NewGuid().ToString('N').Substring(0, 8)

Write-Host '============================================================' -ForegroundColor Yellow
Write-Host ' PSI EXAM READINESS - WINDOWS SECURITY WARNING' -ForegroundColor Yellow
Write-Host '============================================================' -ForegroundColor Yellow
Write-Warning 'Reducing system security increases exposure to malware.'
Write-Warning 'Use compatibility troubleshooting ONLY when needed for PSI testing.'
Write-Warning 'Do not use this on corporate or managed devices without authorization.'
Write-Warning 'Use only a trusted personal computer and network.'
Write-Warning 'After testing, immediately run Restore-SystemSecurity.ps1 and verify Windows Security.'
Write-Host 'The default mode only captures settings; it does not change them.'

if ($TemporarilyPauseRealtimeScanning) {
    if (Test-Path -LiteralPath $pending) {
        throw "A previous preparation is pending. Run Restore-SystemSecurity.ps1 first. Backup: $pending"
    }
    Write-Warning 'You requested a temporary pause of Defender real-time scanning.'
    Write-Warning 'Only proceed if PSI troubleshooting requires it. Do not disable Tamper Protection.'
    if ((Read-Host 'Type I UNDERSTAND to continue') -cne 'I UNDERSTAND') {
        Write-Host 'Cancelled. No settings were changed.'
        return
    }
}

function Read-SnapshotSection {
    param([scriptblock]$Reader)
    try {
        $data = @(& $Reader)
        [pscustomobject]@{ Captured = $true; Data = $data; Error = $null }
    } catch {
        [pscustomobject]@{ Captured = $false; Data = @(); Error = $_.Exception.Message }
    }
}

function Read-RegistryValue {
    param([string]$Path, [string]$Name)

    $keyExists = Test-Path -LiteralPath $Path
    $valueExists = $false
    $kind = $null
    $value = $null
    if ($keyExists) {
        $key = Get-Item -LiteralPath $Path
        if ($key.GetValueNames() -contains $Name) {
            $valueExists = $true
            $kind = $key.GetValueKind($Name).ToString()
            $value = $key.GetValue(
                $Name, $null,
                [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
            )
        }
    }
    [pscustomobject]@{
        Path = $Path
        Name = $Name
        KeyExists = $keyExists
        ValueExists = $valueExists
        Kind = $kind
        Value = $value
    }
}

if (-not (Test-Path -LiteralPath $root)) {
    New-Item -Path $root -ItemType Directory -Force | Out-Null
}
if ($TemporarilyPauseRealtimeScanning) {
    $destination = $pending
} else {
    $destination = Join-Path $root "Audit-$timestamp-$runId"
}
New-Item -Path $destination -ItemType Directory -ErrorAction Stop | Out-Null

# Capture the exact preferences instead of assuming the Windows defaults.
$defender = Read-SnapshotSection {
    Get-MpPreference -ErrorAction Stop | Select-Object `
        DisableRealtimeMonitoring, DisableBehaviorMonitoring, DisableIOAVProtection, `
        DisableScriptScanning, DisableBlockAtFirstSeen, SubmitSamplesConsent, MAPSReporting
}
$defenderStatus = Read-SnapshotSection {
    Get-MpComputerStatus -ErrorAction Stop | Select-Object `
        AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, IsTamperProtected
}
$firewall = Read-SnapshotSection {
    Get-NetFirewallProfile -PolicyStore PersistentStore -ErrorAction Stop |
        Select-Object Name, Enabled
}
$firewallEffective = Read-SnapshotSection {
    Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop |
        Select-Object Name, Enabled
}

$registryTargets = @(
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer'; Name = 'SmartScreenEnabled' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableSmartScreen' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\PhishingFilter'; Name = 'EnabledV9' },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'EnableLUA' },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'ConsentPromptBehaviorAdmin' },
    @{ Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'PromptOnSecureDesktop' },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'; Name = 'Enabled' },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'EnableVirtualizationBasedSecurity' },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'LsaCfgFlags' }
)
$registry = foreach ($target in $registryTargets) {
    $path = $target.Path
    $name = $target.Name
    [pscustomobject]@{
        Path = $path
        Name = $name
        Snapshot = (Read-SnapshotSection {
            Read-RegistryValue -Path $path -Name $name
        })
    }
}

$mitigations = Read-SnapshotSection {
    Get-ProcessMitigation -System -ErrorAction Stop | Out-String
}
$mitigationXml = Read-SnapshotSection {
    $xmlPath = Join-Path $destination 'ExploitProtection.xml'
    Get-ProcessMitigation -RegistryConfigFilePath $xmlPath -ErrorAction Stop | Out-Null
    if (-not (Test-Path -LiteralPath $xmlPath)) {
        throw 'The mitigation export did not create an XML file.'
    }
    'ExploitProtection.xml'
}
$features = foreach ($feature in @(
    'Microsoft-Hyper-V-All',
    'VirtualMachinePlatform',
    'WindowsHypervisorPlatform',
    'Containers-DisposableClientVM'
)) {
    [pscustomobject]@{
        FeatureName = $feature
        Snapshot = (Read-SnapshotSection {
            Get-WindowsOptionalFeature -Online -FeatureName $feature -ErrorAction Stop |
                Select-Object FeatureName, @{Name='State'; Expression={$_.State.ToString()}}
        })
    }
}

$snapshot = [ordered]@{
    SchemaVersion = 1
    CapturedAt = (Get-Date).ToString('o')
    ComputerName = $env:COMPUTERNAME
    UserSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    PauseRequested = [bool]$TemporarilyPauseRealtimeScanning
    DefenderPreferences = $defender
    DefenderStatus = $defenderStatus
    FirewallPersistentProfiles = $firewall
    FirewallEffectiveProfiles = $firewallEffective
    Registry = @($registry)
    SystemMitigations = $mitigations
    ExploitProtectionExport = $mitigationXml
    OptionalFeatures = @($features)
}

$snapshotPath = Join-Path $destination 'OriginalSettings.json'
$snapshot | ConvertTo-Json -Depth 12 | Set-Content -LiteralPath $snapshotPath -Encoding UTF8
# Verify the serialized snapshot can actually be parsed before any setting changes.
$verified = Get-Content -LiteralPath $snapshotPath -Raw | ConvertFrom-Json
if ($verified.SchemaVersion -ne 1 -or $verified.ComputerName -ne $env:COMPUTERNAME) {
    throw 'Snapshot verification failed. No security settings were changed.'
}
Write-Host "Original settings saved: $snapshotPath" -ForegroundColor Green

$journal = Join-Path $destination 'Changes.log'
function Write-Journal {
    param([string]$Message)
    Add-Content -LiteralPath $journal -Value "$(Get-Date -Format o) $Message" -Encoding UTF8
}

# Report incomplete sections without presenting unsupported settings as disabled.
foreach ($sectionName in @('DefenderPreferences','DefenderStatus','FirewallPersistentProfiles',
    'FirewallEffectiveProfiles','SystemMitigations','ExploitProtectionExport')) {
    $section = $snapshot[$sectionName]
    if (-not $section.Captured) { Write-Warning "$sectionName capture failed: $($section.Error)" }
}
foreach ($entry in @($registry) + @($features)) {
    if (-not $entry.Snapshot.Captured) {
        Write-Warning "Setting capture failed: $($entry.Snapshot.Error)"
    }
}

if (-not $TemporarilyPauseRealtimeScanning) {
    Write-Journal 'Audit only; no security settings changed.'
    Write-Host 'Audit complete. No security settings were changed.' -ForegroundColor Green
    return
}

# Archive an unsuccessful preflight without creating a false pending change.
function Close-UnchangedPreflight {
    param([string]$Reason)
    Write-Journal "No security changes made: $Reason"
    $archive = "Unchanged-$timestamp-$runId"
    Rename-Item -LiteralPath $destination -NewName $archive -ErrorAction Stop
    Write-Warning $Reason
    Write-Host "Snapshot retained in $(Join-Path $root $archive)."
}

# Do not make changes if the actual pre-test Defender state is unknown.
if (-not $verified.DefenderPreferences.Captured -or
    -not $verified.DefenderStatus.Captured -or
    $verified.DefenderPreferences.Data.Count -ne 1 -or
    $verified.DefenderStatus.Data.Count -ne 1) {
    Close-UnchangedPreflight 'Defender baseline could not be established. No security settings were changed.'
    return
}
$original = $verified.DefenderPreferences.Data[0].DisableRealtimeMonitoring
$originalStatus = $verified.DefenderStatus.Data[0]
if ($original -isnot [bool] -or $original -ne $false -or
    $originalStatus.RealTimeProtectionEnabled -ne $true -or
    $originalStatus.AMRunningMode -ne 'Normal') {
    Close-UnchangedPreflight 'Defender was not confirmed active in normal mode. No security settings were changed. Review Windows Security.'
    return
}

if ($originalStatus.IsTamperProtected -ne $false) {
    Close-UnchangedPreflight 'Tamper Protection is enabled or unknown. Skipping the pause; consult PSI support if necessary.'
    return
}

# Record intent first so the restoration script remains usable if interrupted.
Write-Journal 'Requested temporary real-time scanning pause.'
try {
    Set-MpPreference -DisableRealtimeMonitoring $true -ErrorAction Stop
    $current = Get-MpComputerStatus -ErrorAction Stop
    if ($current.RealTimeProtectionEnabled -ne $false) {
        throw 'Defender did not report real-time protection as paused.'
    }
    Write-Journal 'Verified real-time scanning paused.'
    Write-Warning 'Real-time scanning is paused. Complete PSI troubleshooting promptly.'
} catch {
    Write-Journal "Pause not verified: $($_.Exception.Message)"
    Write-Warning "Pause failed or could not be verified: $($_.Exception.Message)"
    Write-Warning 'Run Restore-SystemSecurity.ps1 to check recovery. Do not bypass managed policies or Tamper Protection.'
    exit 1
}
Write-Host 'After testing: run .\Restore-SystemSecurity.ps1 immediately.' -ForegroundColor Yellow
