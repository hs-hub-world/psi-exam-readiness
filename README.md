# psi-exam-readiness
PowerShell toolkit for preparing Windows workstations for PSI online proctored exams, identifying potential system conflicts, checking compatibility, and restoring system settings after the exam.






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
