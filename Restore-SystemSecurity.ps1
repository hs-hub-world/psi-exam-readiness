#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Restore the Defender setting changed by Make-SystemPSIReady.ps1.
.DESCRIPTION
    Restores only the real-time scanning setting modified by the companion
    script. The other captured settings were audited, not modified.
    Uses the original snapshot; retains it after verified restoration.
    Run as the same elevated Windows user who ran the preparation script.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0
$root = Join-Path $env:LOCALAPPDATA 'PSIExamReadiness'
$pending = Join-Path $root 'Pending'
$path = Join-Path $pending 'OriginalSettings.json'
$journal = Join-Path $pending 'Changes.log'

if (-not (Test-Path -LiteralPath $pending)) {
    Write-Host 'No pending PSI preparation found for this Windows account.'
    return
}
if (-not (Test-Path -LiteralPath $path)) {
    throw "Pending folder has no valid original snapshot. Review Windows Security manually: $pending"
}
$snapshot = Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
if ($snapshot.SchemaVersion -ne 1 -or
    $snapshot.ComputerName -ne $env:COMPUTERNAME -or
    $snapshot.UserSid -ne [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value -or
    $snapshot.PauseRequested -ne $true) {
    throw 'Snapshot is not a matching pending preparation for this computer and user.'
}
if (-not $snapshot.DefenderPreferences.Captured -or
    -not $snapshot.DefenderStatus.Captured -or
    $snapshot.DefenderPreferences.Data.Count -ne 1 -or
    $snapshot.DefenderStatus.Data.Count -ne 1) {
    throw 'Original Defender state was not captured. Review Windows Security manually.'
}
$original = $snapshot.DefenderPreferences.Data[0].DisableRealtimeMonitoring
$originalStatus = $snapshot.DefenderStatus.Data[0]
if ($original -isnot [bool]) {
    throw 'Invalid original Defender preference. No settings were changed.'
}

function Write-Journal {
    param([string]$Message)
    Add-Content -LiteralPath $journal -Value "$(Get-Date -Format o) $Message" -Encoding UTF8
}

if ($original -eq $false -and
    $originalStatus.RealTimeProtectionEnabled -eq $true -and
    $originalStatus.AMRunningMode -eq 'Normal') {
    try {
        # Safe recovery also covers interruption between changing and logging.
        $preference = Get-MpPreference -ErrorAction Stop
        $status = Get-MpComputerStatus -ErrorAction Stop
        if ($preference.DisableRealtimeMonitoring -ne $false -or
            $status.RealTimeProtectionEnabled -ne $true) {
            Set-MpPreference -DisableRealtimeMonitoring $false -ErrorAction Stop
            $preference = Get-MpPreference -ErrorAction Stop
            $status = Get-MpComputerStatus -ErrorAction Stop
        }
        if ($preference.DisableRealtimeMonitoring -ne $false -or
            $status.RealTimeProtectionEnabled -ne $true) {
            throw 'Defender did not report real-time protection as enabled.'
        }
        Write-Journal 'Verified original enabled real-time protection restored.'
    } catch {
        Write-Journal "Restoration not verified: $($_.Exception.Message)"
        Write-Warning 'Restoration was not verified. The original snapshot remains pending.'
        Write-Warning 'Check Windows Security now and contact your administrator if necessary.'
        throw
    }
} else {
    # Preparation refuses to change Defender if it was not active originally.
    # Never weaken security during the recovery process.
    Write-Journal 'No eligible Defender change; original state was not active in normal mode.'
    Write-Warning 'No eligible change to restore. Review your existing Windows Security settings.'
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$runId = [guid]::NewGuid().ToString('N').Substring(0, 8)
$archiveName = "Closed-$timestamp-$runId"
Rename-Item -LiteralPath $pending -NewName $archiveName -ErrorAction Stop
Write-Host "Recovery closed. Original snapshot and journal retained in $(Join-Path $root $archiveName)." -ForegroundColor Green
Write-Host 'Review Windows Security to confirm protections are active.'
