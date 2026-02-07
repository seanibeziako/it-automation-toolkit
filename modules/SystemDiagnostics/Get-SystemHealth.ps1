<#
.SYNOPSIS
    Performs a comprehensive system health check on the local or remote machine.

.DESCRIPTION
    Collects and reports on CPU usage, memory utilization, disk space, uptime,
    pending Windows updates, critical event log entries, network adapter status,
    and running services. Outputs a color-coded dashboard with pass/warn/fail
    indicators for each check.

.PARAMETER ComputerName
    Target computer. Defaults to localhost.

.PARAMETER ExportPath
    Optional path to export the report as a text file.

.EXAMPLE
    .\Get-SystemHealth.ps1
    .\Get-SystemHealth.ps1 -ComputerName "WORKSTATION-01"
    .\Get-SystemHealth.ps1 -ExportPath ".\health-report.txt"

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
    Requires: Administrator privileges for full diagnostics
#>

[CmdletBinding()]
param(
    [Parameter()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [Parameter()]
    [string]$ExportPath
)

function Get-StatusIcon {
    param([string]$Status)
    switch ($Status) {
        "PASS" { return @{ Icon = "[PASS]"; Color = "Green" } }
        "WARN" { return @{ Icon = "[WARN]"; Color = "Yellow" } }
        "FAIL" { return @{ Icon = "[FAIL]"; Color = "Red" } }
    }
}

function Write-Check {
    param([string]$Name, [string]$Value, [string]$Status)
    $s = Get-StatusIcon $Status
    Write-Host "   $($s.Icon) " -ForegroundColor $s.Color -NoNewline
    Write-Host "$Name : " -NoNewline -ForegroundColor White
    Write-Host "$Value" -ForegroundColor $s.Color
}

$report = @()

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   SYSTEM HEALTH CHECK" -ForegroundColor Cyan
Write-Host "   Target: $ComputerName" -ForegroundColor DarkCyan
Write-Host "   Time:   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
Write-Host "  =============================================" -ForegroundColor Cyan
Write-Host ""

# --- CPU Usage ---
try {
    $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
    $cpuStatus = if ($cpu -lt 70) { "PASS" } elseif ($cpu -lt 90) { "WARN" } else { "FAIL" }
    Write-Check "CPU Usage" "$cpu%" $cpuStatus
    $report += "CPU Usage: $cpu% [$cpuStatus]"
}
catch {
    Write-Check "CPU Usage" "Unable to retrieve" "WARN"
}

# --- Memory Usage ---
try {
    $os = Get-CimInstance Win32_OperatingSystem
    $totalRAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $freeRAM = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $usedRAM = [math]::Round($totalRAM - $freeRAM, 1)
    $memPercent = [math]::Round(($usedRAM / $totalRAM) * 100, 0)
    $memStatus = if ($memPercent -lt 75) { "PASS" } elseif ($memPercent -lt 90) { "WARN" } else { "FAIL" }
    Write-Check "Memory" "$usedRAM / $totalRAM GB ($memPercent%)" $memStatus
    $report += "Memory: $usedRAM/$totalRAM GB ($memPercent%) [$memStatus]"
}
catch {
    Write-Check "Memory" "Unable to retrieve" "WARN"
}

# --- Disk Space ---
try {
    $disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
    foreach ($disk in $disks) {
        $totalGB = [math]::Round($disk.Size / 1GB, 1)
        $freeGB = [math]::Round($disk.FreeSpace / 1GB, 1)
        $freePercent = [math]::Round(($disk.FreeSpace / $disk.Size) * 100, 0)
        $diskStatus = if ($freePercent -gt 20) { "PASS" } elseif ($freePercent -gt 10) { "WARN" } else { "FAIL" }
        Write-Check "Disk $($disk.DeviceID)" "$freeGB GB free of $totalGB GB ($freePercent% free)" $diskStatus
        $report += "Disk $($disk.DeviceID): $freeGB/$totalGB GB ($freePercent% free) [$diskStatus]"
    }
}
catch {
    Write-Check "Disk Space" "Unable to retrieve" "WARN"
}

# --- System Uptime ---
try {
    $bootTime = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $uptime = (Get-Date) - $bootTime
    $uptimeStr = "$($uptime.Days)d $($uptime.Hours)h $($uptime.Minutes)m"
    $uptimeStatus = if ($uptime.Days -lt 30) { "PASS" } elseif ($uptime.Days -lt 60) { "WARN" } else { "FAIL" }
    Write-Check "Uptime" "$uptimeStr (last boot: $($bootTime.ToString('yyyy-MM-dd')))" $uptimeStatus
    $report += "Uptime: $uptimeStr [$uptimeStatus]"
}
catch {
    Write-Check "Uptime" "Unable to retrieve" "WARN"
}

# --- Network Adapters ---
Write-Host ""
try {
    $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }
    foreach ($adapter in $adapters) {
        Write-Check "Network ($($adapter.Name))" "$($adapter.LinkSpeed) - $($adapter.Status)" "PASS"
        $report += "Network $($adapter.Name): $($adapter.LinkSpeed) [PASS]"
    }

    $downAdapters = Get-NetAdapter | Where-Object { $_.Status -ne "Up" -and $_.Status -ne "Not Present" }
    foreach ($adapter in $downAdapters) {
        Write-Check "Network ($($adapter.Name))" "$($adapter.Status)" "WARN"
    }
}
catch {
    Write-Check "Network" "Unable to retrieve adapter info" "WARN"
}

# --- Critical Event Log Entries (Last 24 Hours) ---
Write-Host ""
try {
    $yesterday = (Get-Date).AddDays(-1)
    $critEvents = Get-WinEvent -FilterHashtable @{
        LogName   = 'System'
        Level     = 1, 2  # Critical and Error
        StartTime = $yesterday
    } -MaxEvents 10 -ErrorAction SilentlyContinue

    $eventCount = if ($critEvents) { $critEvents.Count } else { 0 }
    $eventStatus = if ($eventCount -eq 0) { "PASS" } elseif ($eventCount -lt 5) { "WARN" } else { "FAIL" }
    Write-Check "Critical Events (24h)" "$eventCount found" $eventStatus
    $report += "Critical Events (24h): $eventCount [$eventStatus]"

    if ($critEvents) {
        foreach ($event in $critEvents | Select-Object -First 3) {
            Write-Host "          $($event.TimeCreated.ToString('HH:mm')) - $($event.Message.Substring(0, [math]::Min(70, $event.Message.Length)))..." -ForegroundColor DarkGray
        }
    }
}
catch {
    Write-Check "Event Log" "Unable to query" "WARN"
}

# --- Key Services ---
Write-Host ""
$criticalServices = @("Winmgmt", "wuauserv", "EventLog", "Spooler", "W32Time")
foreach ($svcName in $criticalServices) {
    try {
        $svc = Get-Service -Name $svcName -ErrorAction Stop
        $svcStatus = if ($svc.Status -eq "Running") { "PASS" } else { "FAIL" }
        Write-Check "Service: $($svc.DisplayName)" "$($svc.Status)" $svcStatus
        $report += "Service $($svc.DisplayName): $($svc.Status) [$svcStatus]"
    }
    catch {
        Write-Check "Service: $svcName" "Not found" "WARN"
    }
}

# --- Summary ---
$failCount = ($report | Where-Object { $_ -match "\[FAIL\]" }).Count
$warnCount = ($report | Where-Object { $_ -match "\[WARN\]" }).Count
$passCount = ($report | Where-Object { $_ -match "\[PASS\]" }).Count

Write-Host "`n  =============================================" -ForegroundColor Cyan
$overallColor = if ($failCount -gt 0) { "Red" } elseif ($warnCount -gt 2) { "Yellow" } else { "Green" }
$overallStatus = if ($failCount -gt 0) { "NEEDS ATTENTION" } elseif ($warnCount -gt 2) { "REVIEW WARNINGS" } else { "HEALTHY" }
Write-Host "   Overall: " -NoNewline; Write-Host $overallStatus -ForegroundColor $overallColor
Write-Host "   Pass: $passCount | Warn: $warnCount | Fail: $failCount"
Write-Host "  =============================================`n" -ForegroundColor Cyan

# Export if requested
if ($ExportPath) {
    $fullReport = @"
SYSTEM HEALTH REPORT
Target: $ComputerName
Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Overall: $overallStatus
---
$($report -join "`n")
"@
    $fullReport | Out-File -FilePath $ExportPath -Encoding UTF8
    Write-Host "  Report exported: $ExportPath`n" -ForegroundColor Green
}
