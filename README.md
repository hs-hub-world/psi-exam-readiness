# psi-exam-readiness
PowerShell toolkit for preparing Windows workstations for PSI online proctored exams, identifying potential system conflicts, checking compatibility, and restoring system settings after the exam.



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

## Prerequisites

- A Windows version supported by PSI.
- Windows PowerShell 5.1 or later.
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
5. Run the following script:

   ```powershell
   .\Make-SystemPSIReady.ps1
   ```

By default, the script captures your existing system configuration
without modifying security settings.

Only use optional troubleshooting modes when necessary and authorized.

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

Verify that Windows security protections are functioning normally.

If your display resolution or scaling has changed, review your
Windows Display Settings after the exam.

## Configuration Backup

The original system configuration and change history are stored in:

```text
%LOCALAPPDATA%\PSIExamReadiness\
```

Keep these backup files private. Do not upload them to GitHub.

## Disclaimer

This is an independent, community-developed utility.

It is not affiliated with, endorsed by, or officially supported
by PSI, Microsoft, the Linux Foundation, or CNCF.

This toolkit does not guarantee exam compatibility or successful
exam delivery. Users are responsible for reviewing the scripts
and following their exam provider's official requirements.




## **Unblocking Downloaded PowerShell Scripts**

After downloading the PowerShell scripts, Windows may block their execution as a security precaution.

### **Method 1 — Windows File Explorer**

1. Review the script contents and verify that you trust the source.
2. Right-click the downloaded `.ps1` file.
3. Select **Properties**.
4. Under the **General** tab, locate the **Security** section.
5. Check **Unblock**, if present.
6. Click **Apply**, then **OK**.

### **Method 2 — PowerShell**

After reviewing and trusting the scripts, run:

```
Unblock-File -Path .\Make-SystemPSIReady.ps1
Unblock-File -Path .\Restore-SystemSecurity.ps1
```

> [!IMPORTANT]\
> Unblock only files from trusted sources. There is no need to disable or change the system-wide PowerShell execution policy.

<img width="534" height="623" alt="image" src="https://github.com/user-attachments/assets/a2bf6a6d-e478-4839-b296-88426ff77848" />
