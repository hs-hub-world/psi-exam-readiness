
# psi-exam-readiness

PowerShell toolkit for preparing Windows workstations for PSI online
proctored exams, capturing system security configurations, identifying
potential compatibility conflicts, and restoring modified settings
after the exam.

## ⚠️ Security Warning

This toolkit is intended exclusively for PSI exam readiness and
compatibility troubleshooting.

Reducing Windows security protections may expose your computer to
security threats.

- Use only when necessary for exam-related troubleshooting.
- Do not use on corporate-managed computers without authorization.
- Do not leave security protections disabled after testing.
- Always run the restoration script after completing your exam.
- Verify that Windows security protections are functioning normally.
- Review and understand the PowerShell scripts before executing them.

## Prerequisites

- A Windows version supported by PSI.
- Windows PowerShell 5.1.
- Local administrator privileges.
- A stable and trusted internet connection.
- A functional webcam and microphone.
- Only one active monitor.
- Successful completion of the official PSI system check.

## Before Your Exam

1. Save your work and close unnecessary applications.
2. Disconnect additional monitors.
3. Disconnect from VPN services.
4. Open Windows PowerShell as Administrator.
5. Navigate to the directory containing the downloaded scripts.

### Option 1 — Audit-Only Mode (Recommended)

```powershell
.\Make-SystemPSIReady.ps1
```

By default, the script captures your existing system configuration
without modifying security settings.

The captured configuration includes:

- Microsoft Defender preferences and protection status.
- Windows Firewall profiles.
- Windows SmartScreen settings.
- User Account Control (UAC).
- Exploit Protection policies.
- Memory Integrity (HVCI).
- Virtualization-Based Security (VBS).
- Hyper-V and other Windows virtualization features.

### Option 2 — Temporary Compatibility Troubleshooting

If PSI support identifies Microsoft Defender real-time scanning
as a compatibility issue, the following optional parameter is available:

```powershell
.\Make-SystemPSIReady.ps1 -TemporarilyPauseRealtimeScanning
```

The script will:

1. Display a security warning.
2. Request explicit confirmation by asking you to type `I UNDERSTAND`.
3. Capture the original security configuration.
4. Check the current Microsoft Defender protection status.
5. Attempt to temporarily pause real-time scanning.
6. Verify the resulting protection status.
7. Record the operation in a change log.

> [!WARNING]
> This option temporarily reduces system security. Use it only when
> necessary and authorized for PSI compatibility troubleshooting.
> Restore protection immediately after testing.

### Security Protection Limitations

The script does not automatically disable:

- Windows Firewall.
- User Account Control (UAC).
- Windows SmartScreen.
- Tamper Protection.
- Exploit Protection.
- Memory Integrity (HVCI).
- Virtualization-Based Security (VBS).
- Hyper-V or other virtualization features.

If Tamper Protection or organizational policies prevent the requested
change, do not bypass those protections. Contact PSI technical support
or your system administrator.

## What to Expect During Your PSI Exam

Do not panic if you notice changes to your display or desktop
environment when launching the PSI Secure Browser.

Depending on your system configuration, you may experience:

- Changes in screen resolution or display scaling.
- Different application window sizes or font sizes.
- Prompts to close incompatible background applications.
- Webcam and microphone permission requests.
- Temporary restrictions on normal desktop functionality.

The PowerShell toolkit itself does not modify screen resolution.

If you experience persistent display problems during the exam,
contact your PSI proctor or technical support.

## After Your Exam

Once the exam has been completed and the PSI Secure Browser has
been closed, open Windows PowerShell as Administrator and run:

```powershell
.\Restore-SystemSecurity.ps1
```

Use the same Windows account that was used to execute the
preparation script.

The restoration script will:

- Locate the original configuration snapshot.
- Validate that it belongs to the current computer and Windows user.
- Restore the security setting modified by the preparation script.
- Verify that Microsoft Defender real-time protection is enabled,
  when applicable.
- Preserve the original configuration and operation history.
- Report any restoration failures.

> [!IMPORTANT]
> Always verify that Windows security protections are functioning
> normally after completing the restoration process.

If your display resolution or scaling has changed, review your
Windows Display Settings after the exam.

## Configuration Backup

The original system configuration and change history are stored in:

```text
%LOCALAPPDATA%\PSIExamReadiness\
```

The backup may contain:

| File | Description |
| --- | --- |
| OriginalSettings.json | Original system security configuration |
| ExploitProtection.xml | Exported exploit protection policies |
| Changes.log | Preparation and restoration operation history |

An existing pending preparation backup is protected from accidental
overwriting.

Keep these backup files private. Do not upload them to GitHub.

## Unblocking Downloaded PowerShell Scripts

After downloading the PowerShell scripts, Windows may block their
execution as a security precaution.

### Method 1 — Windows File Explorer

1. Review the script contents and verify that you trust the source.
2. Right-click the downloaded `.ps1` file.
3. Select **Properties**.
4. Under the **General** tab, locate the **Security** section.
5. Check **Unblock**, if present.
6. Click **Apply**, then **OK**.

### Method 2 — PowerShell

After reviewing and trusting the scripts, run:

```powershell
Unblock-File -Path .\Make-SystemPSIReady.ps1
Unblock-File -Path .\Restore-SystemSecurity.ps1
```

> [!IMPORTANT]
> Unblock only files from trusted sources. There is no need to
> disable or change the system-wide PowerShell execution policy.

<img width="534" height="623" alt="Unblocking a downloaded PowerShell script" src="https://github.com/user-attachments/assets/a2bf6a6d-e478-4839-b296-88426ff77848" />

## Official Resources

- [PSI System Requirements](https://www.psiexams.com/test-takers/system-requirements/)
- [Linux Foundation Certification FAQ](https://docs.linuxfoundation.org/tc-docs/certification/faq-cka-ckad-cks)
- [Microsoft PowerShell Unblock-File Documentation](https://learn.microsoft.com/powershell/module/microsoft.powershell.utility/unblock-file)

## Disclaimer

This is an independent, community-developed utility.

It is not affiliated with, endorsed by, or officially supported
by PSI, Microsoft, the Linux Foundation, or CNCF.

This toolkit does not guarantee exam compatibility or successful
exam delivery. Users are responsible for reviewing the scripts
and following their exam provider's official requirements.

Compatibility and behavior may vary depending on the Windows
version, system configuration, and applicable security policies.
