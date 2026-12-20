# psi-exam-readiness

Windows PowerShell scripts designed to help candidates address unexpected system compatibility issues and last-minute complications before PSI online proctored exams. This guide covers `Disable-PSIExamSecurity.ps1` and its recovery companion, `Enable-PSIExamSecurity.ps1`.

> [!CAUTION]
> The preparation script attempts to disable multiple Windows protections across the computer. Changes can persist after a restart and affect applications outside the exam. **It does not save your original settings or automatically undo changes.** The recovery script applies preset values. It cannot reconstruct your exact pre-exam configuration.

## Security warning and confirmation

`Disable-PSIExamSecurity.ps1` displays a built-in security warning and waits for confirmation before changing any Windows settings. The warning lists the affected protections and explains that changes may persist after a restart.

```text
Type "I UNDERSTAND" to acknowledge or press Enter to cancel:
```

| Your response | What happens next |
| --- | --- |
| Type `I UNDERSTAND` exactly, including capitalization | The script displays “Security warning acknowledged.” and immediately begins attempting the changes below. |
| Press Enter or type anything else | The script displays “Operation cancelled. No changes were made.” and exits before changing any settings. |

**Confirmation is case-sensitive and applies to the entire run.** The script does not ask again before each change.

## What the preparation script can change

| Component | Changes the script attempts |
| --- | --- |
| Microsoft Defender Antivirus | Disable real-time, behavior, download and script scanning, Block at First Sight, sample submission and cloud reporting |
| SmartScreen | Change Windows and legacy Edge reputation-check settings |
| User Account Control (UAC) | Disable Admin Approval Mode and reduce elevation prompts |
| Windows Firewall | Disable the Domain, Private and Public firewall profiles |
| Exploit Protection | Disable system-wide exploit mitigations. Invalid mitigation names can cause the entire command to fail. |
| Memory Integrity, VBS and Credential Guard | Request that Windows disable these protections |
| Virtualization features | Disable Hyper-V, Virtual Machine Platform, Windows Hypervisor Platform and Windows Sandbox |

These are attempted changes. Windows policies, Tamper Protection, unsupported features or command errors can prevent some of them. The script may stop partway through, leaving earlier changes in place. The final `DONE` message does not verify success.

The preparation script does not run a PSI compatibility check, audit the computer, create a backup, change screen resolution or restart Windows automatically. Some settings take effect only after a restart.

## Before your exam

1. Check the [PSI system requirements](https://www.psiexams.com/test-takers/system-requirements/) and your exam provider's instructions.
2. Run the official PSI system check on the computer and network you plan to use. Test the camera and microphone and confirm that only one monitor is active.
3. Save your work, close unnecessary applications and check your VPN connection against the exam instructions.
4. If the check fails, record the exact error and contact PSI support. A failed check alone does not establish that Windows security settings need to change.

The preparation script targets Windows PowerShell 5.1 and requires administrator privileges for system changes. Review the code before use. Obtain authorization for managed devices. If you cannot recover the original configuration, do not proceed with system changes.

## Display and exam session

Text and windows in the exam desktop may look different from your usual Windows desktop. If the display is unreadable or controls are off-screen, contact your proctor or PSI support before leaving the session.

## After testing or an interrupted run

**If you cancelled at the prompt**, no recovery is needed for that run. Cancelling does not undo changes from earlier runs.

**If you confirmed**, review the affected settings as soon as testing ends or the script stops unexpectedly. Some changes may have taken effect before an error occurred.

### What the recovery script does

`Enable-PSIExamSecurity.ps1` works independently of any saved snapshot. It attempts every section in the table, including features that were already off before testing.

| Component | Recovery behavior |
| --- | --- |
| Defender | Requests real-time, behavior, download and script scanning and Block at First Sight. Sets safe sample submission and advanced cloud reporting. An error can skip the remaining Defender commands. |
| SmartScreen | Writes Windows and legacy Edge settings. Verify the effective browser settings separately. |
| UAC | Requests Admin Approval Mode, consent for non-Windows binaries and secure desktop prompts. |
| Firewall | Requests protection for Domain, Private and Public profiles. |
| Exploit Protection | Requests a system-wide reset. Custom system mitigations are not recovered from a backup. |
| Memory Integrity and VBS | Requests both protections be enabled. |
| Credential Guard | Requests **UEFI lock** through `LsaCfgFlags = 1`. |
| Virtualization | Attempts to enable Hyper-V, Virtual Machine Platform, Windows Hypervisor Platform and Windows Sandbox without asking which were previously enabled. Check the output for failed feature lookups. |

> [!WARNING]
> Review the presets **before running recovery**. Credential Guard with UEFI lock may require physical access to undo. The script also attempts to enable virtualization features even though the console calls them optional. If these settings conflict with your previous configuration or your organization's policy, use a trusted backup or contact your administrator.

### Recovery and verification

1. If the presets match your intended configuration, open Windows PowerShell as Administrator in the folder containing the recovery script and run:

   ```powershell
   .\Enable-PSIExamSecurity.ps1
   ```

2. Review warnings, errors and any “Feature not present or could not enable” messages. The final `DONE` message does not verify recovery.
3. Save your work and restart Windows. The script leaves the restart to you.
4. Open Windows Security. Verify real-time protection, firewall profiles, SmartScreen, exploit protection and Memory Integrity. **Re-enable Tamper Protection manually if you turned it off.** Neither script restores it automatically.
5. Check UAC, Credential Guard and the virtualization features against your intended configuration. If recovery failed or stopped early, review all remaining categories with your administrator.

Neither security script changes screen resolution. The separate `Restore-SystemSecurity.ps1` belongs to the Defender-only snapshot workflow and cannot recover the broader changes described here.

## Downloaded PowerShell scripts

Windows may flag downloaded scripts in **File Explorer → Properties → General → Security**, as shown below. Review the source and contents before trusting any file. Follow your organization's execution policy.

<img width="534" height="623" alt="Windows file properties showing the security notice for a downloaded PowerShell script" src="https://github.com/user-attachments/assets/a2bf6a6d-e478-4839-b296-88426ff77848" />

## Official resources

- [Microsoft Credential Guard configuration and UEFI lock](https://learn.microsoft.com/en-us/windows/security/identity-protection/credential-guard/configure)
- [Microsoft Set-ProcessMitigation reference](https://learn.microsoft.com/en-us/powershell/module/processmitigations/set-processmitigation)
- [PSI system requirements](https://www.psiexams.com/test-takers/system-requirements/)
- [Linux Foundation certification FAQ](https://docs.linuxfoundation.org/tc-docs/certification/faq-cka-ckad-cks)
- [Microsoft PowerShell documentation for downloaded files](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/unblock-file)

## Disclaimer

This independent community project is unaffiliated with PSI, Microsoft, the Linux Foundation and CNCF. It cannot guarantee compatibility or successful exam delivery. Follow your exam provider's current instructions.
