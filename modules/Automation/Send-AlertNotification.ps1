<#
.SYNOPSIS
    Sends automated alert notifications via email for IT events.

.DESCRIPTION
    Monitors for specified conditions and sends formatted email alerts to the IT team.
    Supports alerts for: disk space critical, service failures, failed login attempts,
    and high CPU/memory. Can be scheduled via Task Scheduler for continuous monitoring.

.PARAMETER AlertType
    Type of alert to check: DiskSpace, ServiceDown, FailedLogins, HighCPU, Custom

.PARAMETER Threshold
    Threshold value for the alert (e.g., 10 for 10% disk space remaining).

.PARAMETER SmtpServer
    SMTP server for sending emails.

.PARAMETER Recipients
    Email addresses to receive the alert.

.PARAMETER Sender
    Sender email address.

.EXAMPLE
    .\Send-AlertNotification.ps1 -AlertType DiskSpace -Threshold 10 -Recipients "it@contoso.com"
    .\Send-AlertNotification.ps1 -AlertType ServiceDown -Recipients "it@contoso.com","sysadmin@contoso.com"

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet("DiskSpace", "ServiceDown", "FailedLogins", "HighCPU", "Custom")]
    [string]$AlertType,

    [Parameter()]
    [int]$Threshold = 10,

    [Parameter()]
    [string]$SmtpServer = "smtp.contoso.local",

    [Parameter()]
    [string[]]$Recipients = @("it-alerts@contoso.local"),

    [Parameter()]
    [string]$Sender = "monitoring@contoso.local",

    [Parameter()]
    [string]$CustomMessage
)

$LogPath = "$PSScriptRoot\..\..\logs\alerts.log"

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $entry = "[$timestamp] [$Level] $Message"
    if (-not (Test-Path (Split-Path $LogPath -Parent))) {
        New-Item -ItemType Directory -Path (Split-Path $LogPath -Parent) -Force | Out-Null
    }
    Add-Content -Path $LogPath -Value $entry
}

function New-AlertEmail {
    param([string]$Subject, [string]$Body, [string]$Priority = "High")

    $emailParams = @{
        From       = $Sender
        To         = $Recipients
        Subject    = "[IT ALERT] $Subject - $env:COMPUTERNAME"
        Body       = $Body
        BodyAsHtml = $true
        SmtpServer = $SmtpServer
        Priority   = $Priority
    }

    try {
        Send-MailMessage @emailParams
        Write-Log "Alert email sent: $Subject" "SUCCESS"
        Write-Host "   [SENT] Alert delivered to: $($Recipients -join ', ')" -ForegroundColor Green
    }
    catch {
        Write-Log "Failed to send alert: $($_.Exception.Message)" "ERROR"
        Write-Host "   [FAIL] Email send failed. Alert logged locally." -ForegroundColor Red
        # Log alert locally as fallback
        $fallbackPath = "$PSScriptRoot\..\..\logs\unsent-alerts.log"
        "[$((Get-Date).ToString())] $Subject`n$Body`n---" | Add-Content -Path $fallbackPath
    }
}

function Get-HtmlTemplate {
    param([string]$Title, [string]$Content, [string]$Severity)

    $severityColor = switch ($Severity) {
        "Critical" { "#ff4444" }
        "Warning"  { "#ffaa00" }
        "Info"     { "#00aaff" }
        default    { "#00aaff" }
    }

    return @"
<html>
<body style="font-family: Consolas, monospace; background: #1a1a2e; color: #e0e0e0; padding: 20px;">
  <div style="max-width: 600px; margin: 0 auto; background: #16213e; border: 1px solid #0f3460; border-radius: 8px; overflow: hidden;">
    <div style="background: $severityColor; padding: 12px 20px;">
      <h2 style="margin: 0; color: #fff; font-size: 16px;">$Title</h2>
    </div>
    <div style="padding: 20px;">
      <p style="color: #888; font-size: 12px;">Server: $env:COMPUTERNAME | Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')</p>
      $Content
      <hr style="border: 1px solid #0f3460; margin: 20px 0;">
      <p style="color: #666; font-size: 11px;">This is an automated alert from the IT Monitoring System.</p>
    </div>
  </div>
</body>
</html>
"@
}

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   ALERT MONITOR: $AlertType" -ForegroundColor Cyan
Write-Host "  =============================================`n" -ForegroundColor Cyan

switch ($AlertType) {
    "DiskSpace" {
        $disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
        foreach ($disk in $disks) {
            $freePercent = [math]::Round(($disk.FreeSpace / $disk.Size) * 100, 1)
            $freeGB = [math]::Round($disk.FreeSpace / 1GB, 1)

            if ($freePercent -lt $Threshold) {
                Write-Host "   [!!] ALERT: $($disk.DeviceID) at $freePercent% free ($freeGB GB)" -ForegroundColor Red
                $content = "<p style='color:#ff4444; font-size: 18px;'><strong>$($disk.DeviceID) drive is critically low on space</strong></p>"
                $content += "<p>Free Space: <strong>$freeGB GB ($freePercent%)</strong></p>"
                $content += "<p>Threshold: $Threshold%</p>"
                $content += "<p style='color:#ffaa00;'>Action Required: Free up disk space or expand the volume immediately.</p>"

                $html = Get-HtmlTemplate -Title "Disk Space Critical - $($disk.DeviceID)" -Content $content -Severity "Critical"
                New-AlertEmail -Subject "Disk Space Critical $($disk.DeviceID) ($freePercent%)" -Body $html
            }
            else {
                Write-Host "   [OK] $($disk.DeviceID): $freePercent% free ($freeGB GB)" -ForegroundColor Green
            }
        }
    }

    "ServiceDown" {
        $criticalServices = @("Winmgmt", "wuauserv", "EventLog", "Spooler", "W32Time", "DNS", "NTDS")
        $downServices = @()

        foreach ($svcName in $criticalServices) {
            try {
                $svc = Get-Service -Name $svcName -ErrorAction Stop
                if ($svc.Status -ne "Running") {
                    $downServices += $svc
                    Write-Host "   [!!] $($svc.DisplayName): $($svc.Status)" -ForegroundColor Red
                }
                else {
                    Write-Host "   [OK] $($svc.DisplayName): Running" -ForegroundColor Green
                }
            }
            catch {
                Write-Host "   [--] $svcName: Not installed" -ForegroundColor DarkGray
            }
        }

        if ($downServices.Count -gt 0) {
            $content = "<p style='color:#ff4444;'><strong>$($downServices.Count) critical service(s) are not running:</strong></p><ul>"
            foreach ($svc in $downServices) {
                $content += "<li style='color:#ffaa00;'>$($svc.DisplayName) - Status: $($svc.Status)</li>"
            }
            $content += "</ul><p>Action Required: Investigate and restart these services.</p>"

            $html = Get-HtmlTemplate -Title "Critical Services Down" -Content $content -Severity "Critical"
            New-AlertEmail -Subject "$($downServices.Count) Critical Services Down" -Body $html
        }
    }

    "FailedLogins" {
        try {
            $yesterday = (Get-Date).AddDays(-1)
            $failedLogins = Get-WinEvent -FilterHashtable @{
                LogName = 'Security'
                Id      = 4625
                StartTime = $yesterday
            } -ErrorAction SilentlyContinue

            $count = if ($failedLogins) { $failedLogins.Count } else { 0 }
            Write-Host "   Failed login attempts (24h): $count" -ForegroundColor $(if ($count -gt $Threshold) { "Red" } else { "Green" })

            if ($count -gt $Threshold) {
                $content = "<p style='color:#ff4444;'><strong>$count failed login attempts in the last 24 hours</strong></p>"
                $content += "<p>Threshold: $Threshold</p>"
                $content += "<p>This may indicate a brute force attack or misconfigured service account.</p>"
                $content += "<p style='color:#ffaa00;'>Action Required: Review Security Event Log (Event ID 4625) for source IPs and usernames.</p>"

                $html = Get-HtmlTemplate -Title "Excessive Failed Logins" -Content $content -Severity "Warning"
                New-AlertEmail -Subject "Failed Logins: $count in 24h (threshold: $Threshold)" -Body $html -Priority "Normal"
            }
        }
        catch {
            Write-Host "   Could not query security log (requires elevated permissions)" -ForegroundColor Yellow
        }
    }

    "HighCPU" {
        $cpu = (Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average
        Write-Host "   Current CPU: $cpu%" -ForegroundColor $(if ($cpu -gt $Threshold) { "Red" } else { "Green" })

        if ($cpu -gt $Threshold) {
            $topProcesses = Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 Name, CPU, WorkingSet64
            $content = "<p style='color:#ff4444;'><strong>CPU usage at $cpu% (threshold: $Threshold%)</strong></p>"
            $content += "<p>Top processes:</p><ul>"
            foreach ($proc in $topProcesses) {
                $memMB = [math]::Round($proc.WorkingSet64 / 1MB, 0)
                $content += "<li>$($proc.Name) - CPU: $([math]::Round($proc.CPU, 1))s | Memory: ${memMB}MB</li>"
            }
            $content += "</ul>"

            $html = Get-HtmlTemplate -Title "High CPU Usage" -Content $content -Severity "Warning"
            New-AlertEmail -Subject "CPU at $cpu%" -Body $html -Priority "Normal"
        }
    }

    "Custom" {
        if ($CustomMessage) {
            $content = "<p>$CustomMessage</p>"
            $html = Get-HtmlTemplate -Title "Custom IT Alert" -Content $content -Severity "Info"
            New-AlertEmail -Subject "Custom Alert" -Body $html -Priority "Normal"
        }
        else {
            Write-Host "   Please provide -CustomMessage parameter for custom alerts." -ForegroundColor Yellow
        }
    }
}

Write-Host "`n  =============================================`n" -ForegroundColor Cyan
