#Run this to restore the security settings in your computer post PSI exam
# Enable-PSIExamSecurity.ps1
# Run as Administrator. Some changes require reboot.
# NOTE: You may need to re-enable Tamper Protection manually after this if you disabled it.

$ErrorActionPreference = 'Stop'

function Set-RegDword($Path, $Name, $Value) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -PropertyType DWord -Value $Value -Force | Out-Null
}

Write-Host "== Re-enabling Defender preferences (best-effort) =="

try {
    Set-MpPreference -DisableRealtimeMonitoring $false
    Set-MpPreference -DisableBehaviorMonitoring $false
    Set-MpPreference -DisableIOAVProtection $false
    Set-MpPreference -DisableScriptScanning $false
    Set-MpPreference -DisableBlockAtFirstSeen $false
    Set-MpPreference -SubmitSamplesConsent 1  # 1 = Send safe samples automatically (common default)
    Set-MpPreference -MAPSReporting 2         # 2 = Advanced (often default). Adjust if you prefer Basic.
} catch {
    Write-Warning "Defender preferences may not have applied (Tamper Protection might interfere). $_"
}

Write-Host "== Re-enabling SmartScreen =="

# Back to "On" (common)
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer" "SmartScreenEnabled" 1
Set-RegDword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "EnableSmartScreen" 1
Set-RegDword "HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\PhishingFilter" "EnabledV9" 1

Write-Host "== Re-enabling UAC =="

# UAC on (requires reboot)
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "EnableLUA" 1
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "ConsentPromptBehaviorAdmin" 5
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "PromptOnSecureDesktop" 1

Write-Host "== Re-enabling Firewall (all profiles) =="

Set-NetFirewallProfile -Profile Domain,Public,Private -Enabled True

Write-Host "== Restoring Exploit Protection (System Mitigations) =="

try {
    # Reset system mitigations to defaults
    Set-ProcessMitigation -System -Reset
} catch {
    Write-Warning "Could not reset system mitigations on this SKU/build. $_"
}

Write-Host "== Re-enabling Memory Integrity (HVCI) and VBS =="

# Memory Integrity (HVCI) on
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" "Enabled" 1

# VBS on
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard" "EnableVirtualizationBasedSecurity" 1
# LsaCfgFlags varies by org; 1 or 2 is common. Use 1 to enable basic protections.
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa" "LsaCfgFlags" 1

Write-Host "== Re-enabling Windows virtualization features (optional) =="

$features = @(
    "Microsoft-Hyper-V-All",
    "VirtualMachinePlatform",
    "WindowsHypervisorPlatform",
    "Containers-DisposableClientVM"
)

foreach ($f in $features) {
    try {
        Enable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction Stop | Out-Null
        Write-Host "Enabled feature: $f"
    } catch {
        Write-Host "Feature not present or could not enable: $f"
    }
}

Write-Host ""
Write-Host "DONE. Reboot is strongly recommended (UAC/VBS/HVCI/features)." -ForegroundColor Yellow
Write-Host "After reboot, consider re-enabling Tamper Protection manually in Windows Security if desired." -ForegroundColor Yellow
