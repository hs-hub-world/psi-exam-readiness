# Run this PRE PSI exam to reduce/limit the security to help with the PSI exam (i.e. Copy/Paste issues, video performance issues, etc..)
# Disable-PSIExamSecurity.ps1
# Run as Administrator. Some changes require reboot.
# NOTE: Tamper Protection must be OFF manually for Defender changes to stick.


Clear-Host

Write-Host @"

============================================================
              PSI EXAM SYSTEM PREPARATION
                   SECURITY WARNING
============================================================

You are about to make significant changes to your Windows
system configuration, including:

  - Microsoft Defender protections
  - Windows SmartScreen
  - User Account Control (UAC)
  - Windows Firewall
  - Windows Exploit Protection
  - Memory Integrity and VBS
  - Credential Guard
  - Hyper-V and virtualization features
  - Windows Sandbox

============================================================
"@ -ForegroundColor Yellow

Write-Host @"

WARNING:

These changes will reduce your system's security and may
affect other installed applications.

- Use ONLY for authorized exam-related troubleshooting.
- Some changes require a system restart.
- Original settings will NOT be backed up automatically.
- Changes may persist after reboot.

IMPORTANT:

Immediately restore your security protections after testing.
Verify that Windows security protections are functioning
normally.

PROCEED AT YOUR OWN RISK.

============================================================

"@ -ForegroundColor Red

$confirmation = Read-Host 'Type "I UNDERSTAND" to acknowledge or press Enter to cancel'

if ($confirmation -cne 'I UNDERSTAND') {
    Write-Host "`nOperation cancelled. No changes were made." -ForegroundColor Green
    return
}

Write-Host "`nSecurity warning acknowledged." -ForegroundColor Yellow



$ErrorActionPreference = 'Stop'

function Set-RegDword($Path, $Name, $Value) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    New-ItemProperty -Path $Path -Name $Name -PropertyType DWord -Value $Value -Force | Out-Null
}

Write-Host "== Disabling Defender realtime features (best-effort) =="

try {
    # Disable Defender realtime protections (may be blocked by Tamper Protection)
    Set-MpPreference -DisableRealtimeMonitoring $true
    Set-MpPreference -DisableBehaviorMonitoring $true
    Set-MpPreference -DisableIOAVProtection $true
    Set-MpPreference -DisableScriptScanning $true
    Set-MpPreference -DisableBlockAtFirstSeen $true
    Set-MpPreference -SubmitSamplesConsent 2  # 2 = Never send
    Set-MpPreference -MAPSReporting 0         # 0 = Disabled
} catch {
    Write-Warning "Defender preferences may not have applied (Tamper Protection likely ON). $_"
}

Write-Host "== Disabling SmartScreen =="

# Windows SmartScreen (system)
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer" "SmartScreenEnabled" 0

# SmartScreen for Edge/Store apps are mostly policy-driven; set common policy keys:
Set-RegDword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\System" "EnableSmartScreen" 0
Set-RegDword "HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\PhishingFilter" "EnabledV9" 0

Write-Host "== Disabling UAC =="

# UAC: 0 = disabled (requires reboot)
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "EnableLUA" 0
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "ConsentPromptBehaviorAdmin" 0
Set-RegDword "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" "PromptOnSecureDesktop" 0

Write-Host "== Disabling Firewall (all profiles) =="

Set-NetFirewallProfile -Profile Domain,Public,Private -Enabled False

Write-Host "== Disabling Exploit Protection (System Mitigations) =="

try {
    # Disable all configurable system mitigations
    Set-ProcessMitigation -System -Disable DEP,SEHOP,ASLR,CFG,StrictHandle,ExtensionPoints,DynamicCode,ControlFlowGuard,ImageLoad,Payload,ChildProcess,FontDisable,Win32k,UserShadowStack
} catch {
    Write-Warning "Exploit protection changes may not fully apply on this SKU/build. $_"
}

Write-Host "== Disabling Memory Integrity (HVCI) and VBS =="

# Memory Integrity (HVCI)
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity" "Enabled" 0

# VBS
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard" "EnableVirtualizationBasedSecurity" 0
Set-RegDword "HKLM:\SYSTEM\CurrentControlSet\Control\Lsa" "LsaCfgFlags" 0

Write-Host "== Disabling Windows virtualization features that often trigger PSI conflicts =="

$features = @(
    "Microsoft-Hyper-V-All",
    "VirtualMachinePlatform",
    "WindowsHypervisorPlatform",
    "Containers-DisposableClientVM" # Windows Sandbox
)

foreach ($f in $features) {
    try {
        Disable-WindowsOptionalFeature -Online -FeatureName $f -NoRestart -ErrorAction Stop | Out-Null
        Write-Host "Disabled feature: $f"
    } catch {
        Write-Host "Feature not present or could not disable: $f"
    }
}

Write-Host ""
Write-Host "DONE. Reboot is strongly recommended for full effect (UAC/VBS/HVCI/features)." -ForegroundColor Yellow
