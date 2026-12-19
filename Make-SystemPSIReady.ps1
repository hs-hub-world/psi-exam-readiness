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
