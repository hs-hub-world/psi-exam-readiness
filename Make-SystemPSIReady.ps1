#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Interactive PSI readiness audit and optional compatibility troubleshooting.
.DESCRIPTION
    Interactive menu by default. Use -AuditOnly for a non-interactive audit.
    The optional, explicitly confirmed troubleshooting
    mode temporarily pauses Microsoft Defender real-time scanning only.
    It does not disable the firewall, UAC, SmartScreen, exploit protection,
    Tamper Protection, VBS, HVCI, Credential Guard, or virtualization features.
    Independent community utility; not affiliated with PSI.
.EXAMPLE
    .\Make-SystemPSIReady.ps1
.EXAMPLE
    .\Make-SystemPSIReady.ps1 -AuditOnly
.EXAMPLE
    .\Make-SystemPSIReady.ps1 -TemporarilyPauseRealtimeScanning
.NOTES
    Run both this script and Restore-SystemSecurity.ps1 using the same elevated
    Windows account. Keep the local snapshot private. Do not commit it to Git.
#>
[CmdletBinding()]
param(
    [switch]$AuditOnly,
    [switch]$TemporarilyPauseRealtimeScanning
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

if ($AuditOnly -and $TemporarilyPauseRealtimeScanning) {
    throw 'Choose either -AuditOnly or -TemporarilyPauseRealtimeScanning, not both.'
}

$root = Join-Path $env:LOCALAPPDATA 'PSIExamReadiness'
$pending = Join-Path $root 'Pending'
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runId = [guid]::NewGuid().ToString('N').Substring(0, 8)

# The menu delegates to the existing command-line modes in a child script
# scope. Neither opening the menu nor selecting audit changes security.
if (-not $AuditOnly -and -not $TemporarilyPauseRealtimeScanning) {
    $entryPath = $PSCommandPath
    $restorePath = Join-Path $PSScriptRoot 'Restore-SystemSecurity.ps1'

    while ($true) {
        Write-Host ''
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Host ' PSI EXAM READINESS TOOLKIT' -ForegroundColor Cyan
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Host '[1] Audit system and display readiness report (recommended)'
        Write-Host '[2] Troubleshoot Defender compatibility (optional)'
        Write-Host '[3] Restore original security settings'
        Write-Host '[4] Exit'
        Write-Host ''
        if (Test-Path -LiteralPath $pending) {
            Write-Warning 'A preparation is pending. Select 3 after troubleshooting or before starting a new preparation.'
        } else {
            Write-Host 'No preparation is pending for this Windows account.' -ForegroundColor DarkGray
        }

        $choice = ([string](Read-Host 'Select 1-4')).Trim()
        try {
            switch ($choice) {
                '1' { & $entryPath -AuditOnly }
                '2' { & $entryPath -TemporarilyPauseRealtimeScanning }
                '3' {
                    if (-not (Test-Path -LiteralPath $restorePath -PathType Leaf)) {
                        Write-Warning 'Restore-SystemSecurity.ps1 must be in the same directory as this script.'
                    } else {
                        & $restorePath
                    }
                }
                '4' {
                    if (Test-Path -LiteralPath $pending) {
                        Write-Warning 'A preparation remains pending. Run restoration immediately after testing.'
                    }
                    Write-Host 'Exiting PSI Exam Readiness Toolkit.'
                    return
                }
                default { Write-Warning 'Invalid selection. Enter 1, 2, 3, or 4.' }
            }
        } catch {
            Write-Warning $_.Exception.Message
            if (Test-Path -LiteralPath $pending) {
                Write-Warning 'A preparation remains pending. Review Windows Security and select option 3.'
            }
        }
    }
}

Write-Host '============================================================' -ForegroundColor Yellow
Write-Host ' PSI EXAM READINESS - WINDOWS SECURITY WARNING' -ForegroundColor Yellow
Write-Host '============================================================' -ForegroundColor Yellow
Write-Warning 'Reducing system security increases exposure to malware.'
Write-Warning 'Use compatibility troubleshooting ONLY when needed for PSI testing.'
Write-Warning 'Do not use this on corporate or managed devices without authorization.'
Write-Warning 'Use only a trusted personal computer and network.'
Write-Warning 'After testing, immediately run Restore-SystemSecurity.ps1 and verify Windows Security.'
if ($AuditOnly) {
    Write-Host 'Audit mode captures settings and displays a report; it does not change system security.'
} else {
    Write-Host 'Troubleshooting mode captures settings before attempting a temporary change.'
}

if ($TemporarilyPauseRealtimeScanning) {
    $recoveryScript = Join-Path $PSScriptRoot 'Restore-SystemSecurity.ps1'
    if (-not (Test-Path -LiteralPath $recoveryScript -PathType Leaf)) {
        throw 'Put Restore-SystemSecurity.ps1 next to this script before attempting any temporary change.'
    }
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

# Local observations only. The official PSI system check remains mandatory
# for evaluating camera, microphone, connectivity, and browser compatibility.
$osInfo = Read-SnapshotSection {
    Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop |
        Select-Object Caption, Version, OSArchitecture
}
$hardwareInfo = Read-SnapshotSection {
    Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop |
        Select-Object TotalPhysicalMemory
}
$displayInfo = Read-SnapshotSection {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $screens = @([System.Windows.Forms.Screen]::AllScreens)
    if ($screens.Count -eq 0) {
        throw 'No displays were reported in this Windows session.'
    }
    foreach ($screen in $screens) {
        [pscustomobject]@{
            Primary = [bool]$screen.Primary
            Width = $screen.Bounds.Width
            Height = $screen.Bounds.Height
        }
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
    OperatingSystem = $osInfo
    Hardware = $hardwareInfo
    Displays = $displayInfo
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

function Show-ReadinessReport {
    param(
        [System.Collections.IDictionary]$Data,
        [string]$Directory
    )

    $lines = New-Object 'System.Collections.Generic.List[string]'

    function Add-ReportLine {
        param(
            [ValidateSet('OK','INFO','REVIEW','UNKNOWN','MANUAL')]
            [string]$Level,
            [string]$Label,
            [string]$Value
        )
        $line = '{0,-10} {1,-35} {2}' -f "[$Level]", $Label, $Value
        $lines.Add($line)
        $color = switch ($Level) {
            'OK'      { 'Green' }
            'REVIEW'  { 'Yellow' }
            'UNKNOWN' { 'Yellow' }
            'MANUAL'  { 'Cyan' }
            default   { 'White' }
        }
        Write-Host $line -ForegroundColor $color
    }

    function Format-BooleanStatus {
        param($Value)
        if ($Value -is [bool]) {
            if ($Value) { return 'Enabled' }
            return 'Disabled'
        }
        if ($null -ne $Value) {
            if ($Value.ToString() -eq 'True') { return 'Enabled' }
            if ($Value.ToString() -eq 'False') { return 'Disabled' }
        }
        return 'Unknown / not reported'
    }

    function Add-RegistryObservation {
        param([string]$Name, [string]$Label)
        $matches = @($Data.Registry | Where-Object { $_.Name -eq $Name })
        if ($matches.Count -ne 1 -or -not $matches[0].Snapshot.Captured -or
            $matches[0].Snapshot.Data.Count -ne 1) {
            Add-ReportLine 'UNKNOWN' $Label 'Could not read configured value'
            return
        }
        $entry = $matches[0].Snapshot.Data[0]
        if (-not $entry.ValueExists) {
            Add-ReportLine 'INFO' $Label 'Not explicitly configured'
        } else {
            # Show the raw configured value, not an assumed effective state.
            Add-ReportLine 'INFO' $Label ("{0} ({1})" -f ($entry.Value -join ', '), $entry.Kind)
        }
    }

    $title = 'PSI EXAM READINESS REPORT - LOCAL OBSERVATIONS'
    $lines.Add($title)
    $lines.Add("Captured: $($Data.CapturedAt)")
    $lines.Add('OK indicates an observed local condition, not PSI certification.')
    $lines.Add('These observations are not a PSI pass/fail result.')
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host $title -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host 'OK means an observed local condition, not a PSI pass/fail result.' -ForegroundColor DarkGray
    Add-ReportLine 'OK' 'Administrator privileges' 'Confirmed'
    if ($Data.OperatingSystem.Captured -and $Data.OperatingSystem.Data.Count -eq 1) {
        $os = $Data.OperatingSystem.Data[0]
        Add-ReportLine 'INFO' 'Windows' ("{0} | {1} | {2}" -f $os.Caption, $os.Version, $os.OSArchitecture)
    } else {
        Add-ReportLine 'UNKNOWN' 'Windows' 'Could not read OS information'
    }
    if ($Data.Hardware.Captured -and $Data.Hardware.Data.Count -eq 1 -and
        $null -ne $Data.Hardware.Data[0].TotalPhysicalMemory) {
        $ram = [math]::Round($Data.Hardware.Data[0].TotalPhysicalMemory / 1GB, 1)
        $ramLevel = if ($ram -lt 8) { 'REVIEW' } else { 'INFO' }
        Add-ReportLine $ramLevel 'Reported physical memory' ("{0} GiB; compare with current PSI requirements" -f $ram)
    } else {
        Add-ReportLine 'UNKNOWN' 'Reported physical memory' 'Could not read memory information'
    }
    if ($Data.Displays.Captured -and $Data.Displays.Data.Count -gt 0) {
        $count = $Data.Displays.Data.Count
        $displayLevel = if ($count -gt 1) { 'REVIEW' } else { 'INFO' }
        Add-ReportLine $displayLevel 'Displays in Windows session' "$count (PSI requires one active display)"
        $index = 0
        foreach ($display in $Data.Displays.Data) {
            $index++
            $primary = if ($display.Primary) { ' (primary)' } else { '' }
            Add-ReportLine 'INFO' "Display $index reported bounds" ("{0} x {1}{2}" -f $display.Width, $display.Height, $primary)
        }
        Add-ReportLine 'MANUAL' 'Actual display resolution' 'Confirm in Windows Display Settings; DPI scaling may affect reported bounds'
    } else {
        Add-ReportLine 'UNKNOWN' 'Displays in Windows session' 'Could not enumerate displays'
    }

    if ($Data.DefenderStatus.Captured -and $Data.DefenderStatus.Data.Count -eq 1) {
        $status = $Data.DefenderStatus.Data[0]
        Add-ReportLine 'INFO' 'Defender operating mode' ([string]$status.AMRunningMode)
        $realtime = Format-BooleanStatus $status.RealTimeProtectionEnabled
        $rtLevel = if ($realtime -eq 'Enabled') { 'OK' } elseif ($realtime -eq 'Disabled') { 'REVIEW' } else { 'UNKNOWN' }
        Add-ReportLine $rtLevel 'Defender real-time protection' $realtime
        $tamper = Format-BooleanStatus $status.IsTamperProtected
        $tamperLevel = if ($tamper -eq 'Enabled') { 'OK' } elseif ($tamper -eq 'Disabled') { 'REVIEW' } else { 'UNKNOWN' }
        Add-ReportLine $tamperLevel 'Tamper Protection' $tamper
    } else {
        Add-ReportLine 'UNKNOWN' 'Defender status' 'Could not read Microsoft Defender status'
    }

    if ($Data.FirewallEffectiveProfiles.Captured -and $Data.FirewallEffectiveProfiles.Data.Count -gt 0) {
        foreach ($profile in $Data.FirewallEffectiveProfiles.Data) {
            $enabled = Format-BooleanStatus $profile.Enabled
            $level = if ($enabled -eq 'Enabled') { 'OK' } elseif ($enabled -eq 'Disabled') { 'REVIEW' } else { 'UNKNOWN' }
            Add-ReportLine $level "Firewall - $($profile.Name)" $enabled
        }
    } else {
        Add-ReportLine 'UNKNOWN' 'Windows Firewall profiles' 'Could not read effective profile settings'
    }

    Add-RegistryObservation 'SmartScreenEnabled' 'SmartScreen (configured)'
    Add-RegistryObservation 'EnableSmartScreen' 'SmartScreen policy (configured)'
    Add-RegistryObservation 'EnableLUA' 'UAC (configured value)'
    Add-RegistryObservation 'Enabled' 'Memory Integrity (configured)'
    Add-RegistryObservation 'EnableVirtualizationBasedSecurity' 'VBS (configured value)'
    Add-RegistryObservation 'LsaCfgFlags' 'Credential Guard (configured)'
    if ($Data.SystemMitigations.Captured -and $Data.ExploitProtectionExport.Captured) {
        Add-ReportLine 'INFO' 'Exploit Protection' 'Captured; see snapshot and XML'
    } else {
        Add-ReportLine 'UNKNOWN' 'Exploit Protection' 'One or more captures failed'
    }

    foreach ($entry in $Data.OptionalFeatures) {
        $label = switch ($entry.FeatureName) {
            'Microsoft-Hyper-V-All'          { 'Hyper-V' }
            'VirtualMachinePlatform'        { 'Virtual Machine Platform' }
            'WindowsHypervisorPlatform'     { 'Windows Hypervisor Platform' }
            'Containers-DisposableClientVM' { 'Windows Sandbox' }
            default                         { $entry.FeatureName }
        }
        if ($entry.Snapshot.Captured -and $entry.Snapshot.Data.Count -eq 1) {
            Add-ReportLine 'INFO' $label ([string]$entry.Snapshot.Data[0].State)
        } else {
            Add-ReportLine 'UNKNOWN' $label 'Not available or could not be queried'
        }
    }

    Add-ReportLine 'MANUAL' 'Webcam and microphone' 'Run the PSI equipment check'
    Add-ReportLine 'MANUAL' 'Internet connection and VPN' 'Verify the connection; avoid VPNs and corporate firewalls'
    Add-ReportLine 'MANUAL' 'Exam browser compatibility' 'Run the official PSI system check'
    Add-ReportLine 'OK' 'Original configuration' 'Snapshot saved'
    if ($Data.PauseRequested) {
        Add-ReportLine 'INFO' 'Snapshot timing' 'Before requested troubleshooting; no change has been made yet'
    } else {
        Add-ReportLine 'OK' 'Audit mode' 'No security settings changed by this audit'
        if (Test-Path -LiteralPath $pending) {
            Add-ReportLine 'REVIEW' 'Previous preparation' 'Pending; restore after testing'
        }
    }

    $lines.Add('')
    $lines.Add('Next steps:')
    $lines.Add('1. Review observations and any unknowns.')
    $lines.Add('2. Run the official PSI system check for your exam.')
    $lines.Add('3. Use optional troubleshooting only if needed and authorized.')
    $lines.Add('4. Restore any temporary security changes immediately after testing.')
    $lines.Add('Official requirements: https://www.psiexams.com/test-takers/system-requirements/')
    $lines.Add('This report does not guarantee compatibility or successful exam delivery.')
    $reportPath = Join-Path $Directory 'ReadinessReport.txt'
    Set-Content -LiteralPath $reportPath -Value $lines.ToArray() -Encoding UTF8

    Write-Host ''
    Write-Host 'NEXT STEPS' -ForegroundColor Cyan
    Write-Host 'Review the report and run the official PSI system check.'
    Write-Host 'Use optional troubleshooting only when required and authorized.'
    Write-Host 'Restore any temporary security changes immediately after testing.'
    Write-Host 'This report is not a PSI pass/fail result.' -ForegroundColor Yellow
    Write-Host "Readiness report saved: $reportPath" -ForegroundColor Green
}

Show-ReadinessReport -Data $snapshot -Directory $destination

# Report incomplete sections without presenting unsupported settings as disabled.
foreach ($sectionName in @('DefenderPreferences','DefenderStatus','FirewallPersistentProfiles',
    'FirewallEffectiveProfiles','SystemMitigations','ExploitProtectionExport',
    'OperatingSystem','Hardware','Displays')) {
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
    throw "Temporary scanning pause not verified. Recovery remains pending."
}
Write-Host 'After testing: run .\Restore-SystemSecurity.ps1 immediately.' -ForegroundColor Yellow
