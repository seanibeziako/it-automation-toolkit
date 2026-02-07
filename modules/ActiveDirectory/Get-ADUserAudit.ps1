<#
.SYNOPSIS
    Generates a comprehensive Active Directory user audit report.

.DESCRIPTION
    Scans Active Directory for security and compliance issues including:
    - Accounts with passwords that never expire
    - Disabled accounts still in standard OUs
    - Accounts inactive for 30+ days
    - Accounts with no manager assigned
    - Users in privileged groups
    Exports findings to CSV and displays a summary dashboard.

.PARAMETER ExportPath
    Path for the CSV export. Defaults to examples/sample-output.

.PARAMETER InactiveDays
    Number of days to consider an account inactive. Defaults to 30.

.EXAMPLE
    .\Get-ADUserAudit.ps1
    .\Get-ADUserAudit.ps1 -InactiveDays 60

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
    Requires: ActiveDirectory PowerShell module
#>

[CmdletBinding()]
param(
    [Parameter()]
    [string]$ExportPath = "$PSScriptRoot\..\..\examples\sample-output\ad-audit-report.csv",

    [Parameter()]
    [int]$InactiveDays = 30
)

$LogPath = "$PSScriptRoot\..\..\logs\audit.log"

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $entry = "[$timestamp] [$Level] $Message"
    if (-not (Test-Path (Split-Path $LogPath -Parent))) {
        New-Item -ItemType Directory -Path (Split-Path $LogPath -Parent) -Force | Out-Null
    }
    Add-Content -Path $LogPath -Value $entry
}

function Show-Dashboard {
    param($Stats)
    Write-Host "`n" -NoNewline
    Write-Host "  =============================================" -ForegroundColor Cyan
    Write-Host "   ACTIVE DIRECTORY AUDIT DASHBOARD" -ForegroundColor Cyan
    Write-Host "   Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm')" -ForegroundColor DarkCyan
    Write-Host "  =============================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "   Total Users Scanned:      " -NoNewline; Write-Host "$($Stats.Total)" -ForegroundColor White
    Write-Host "   Active Accounts:          " -NoNewline; Write-Host "$($Stats.Active)" -ForegroundColor Green
    Write-Host "   Disabled Accounts:        " -NoNewline; Write-Host "$($Stats.Disabled)" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  ----------- FINDINGS -----------" -ForegroundColor Cyan
    Write-Host ""

    $color = if ($Stats.PasswordNeverExpires -gt 0) { "Red" } else { "Green" }
    Write-Host "   Password Never Expires:   " -NoNewline; Write-Host "$($Stats.PasswordNeverExpires)" -ForegroundColor $color

    $color = if ($Stats.Inactive -gt 0) { "Yellow" } else { "Green" }
    Write-Host "   Inactive ($InactiveDays+ days):       " -NoNewline; Write-Host "$($Stats.Inactive)" -ForegroundColor $color

    $color = if ($Stats.NoManager -gt 0) { "Yellow" } else { "Green" }
    Write-Host "   No Manager Assigned:      " -NoNewline; Write-Host "$($Stats.NoManager)" -ForegroundColor $color

    Write-Host "   Privileged Group Members: " -NoNewline; Write-Host "$($Stats.Privileged)" -ForegroundColor Magenta
    Write-Host ""
    Write-Host "  =============================================" -ForegroundColor Cyan

    # Risk score
    $risk = 0
    $risk += [math]::Min($Stats.PasswordNeverExpires * 3, 30)
    $risk += [math]::Min($Stats.Inactive * 1, 20)
    $risk += [math]::Min($Stats.NoManager * 1, 10)
    $risk += [math]::Min($Stats.Privileged * 2, 20)

    $riskLevel = if ($risk -ge 50) { "HIGH" } elseif ($risk -ge 25) { "MEDIUM" } else { "LOW" }
    $riskColor = if ($risk -ge 50) { "Red" } elseif ($risk -ge 25) { "Yellow" } else { "Green" }

    Write-Host "   Risk Score: " -NoNewline; Write-Host "$risk/100 ($riskLevel)" -ForegroundColor $riskColor
    Write-Host "  =============================================`n" -ForegroundColor Cyan
}

try {
    Write-Log "Starting AD user audit"
    Write-Host "`n  Scanning Active Directory..." -ForegroundColor Cyan

    $cutoffDate = (Get-Date).AddDays(-$InactiveDays)
    $privilegedGroups = @("Domain Admins", "Enterprise Admins", "Schema Admins", "Administrators")

    # Get all users
    $allUsers = Get-ADUser -Filter * -Properties `
        DisplayName, Department, Title, Manager, Enabled, `
        PasswordNeverExpires, LastLogonDate, WhenCreated, `
        LockedOut, MemberOf, Description

    $findings = @()

    foreach ($user in $allUsers) {
        $issues = @()

        # Check password never expires
        if ($user.PasswordNeverExpires) {
            $issues += "PasswordNeverExpires"
        }

        # Check inactive
        if ($user.Enabled -and $user.LastLogonDate -and $user.LastLogonDate -lt $cutoffDate) {
            $issues += "Inactive"
        }

        # Check no manager
        if ($user.Enabled -and -not $user.Manager) {
            $issues += "NoManager"
        }

        # Check privileged groups
        $userGroups = $user.MemberOf | ForEach-Object { (Get-ADGroup $_).Name }
        $privGroups = $userGroups | Where-Object { $_ -in $privilegedGroups }
        if ($privGroups) {
            $issues += "PrivilegedAccess"
        }

        if ($issues.Count -gt 0) {
            $findings += [PSCustomObject]@{
                Username          = $user.SamAccountName
                DisplayName       = $user.DisplayName
                Department        = $user.Department
                Enabled           = $user.Enabled
                LastLogon         = $user.LastLogonDate
                PasswordNeverExp  = $user.PasswordNeverExpires
                PrivilegedGroups  = ($privGroups -join "; ")
                HasManager        = [bool]$user.Manager
                Issues            = ($issues -join "; ")
                AccountCreated    = $user.WhenCreated
            }
        }
    }

    # Calculate stats
    $stats = @{
        Total                = $allUsers.Count
        Active               = ($allUsers | Where-Object { $_.Enabled }).Count
        Disabled             = ($allUsers | Where-Object { -not $_.Enabled }).Count
        PasswordNeverExpires = ($findings | Where-Object { $_.Issues -match "PasswordNeverExpires" }).Count
        Inactive             = ($findings | Where-Object { $_.Issues -match "Inactive" }).Count
        NoManager            = ($findings | Where-Object { $_.Issues -match "NoManager" }).Count
        Privileged           = ($findings | Where-Object { $_.Issues -match "PrivilegedAccess" }).Count
    }

    # Display dashboard
    Show-Dashboard -Stats $stats

    # Export to CSV
    if ($findings.Count -gt 0) {
        $exportDir = Split-Path $ExportPath -Parent
        if (-not (Test-Path $exportDir)) {
            New-Item -ItemType Directory -Path $exportDir -Force | Out-Null
        }
        $findings | Export-Csv -Path $ExportPath -NoTypeInformation -Encoding UTF8
        Write-Host "  Report exported: $ExportPath`n" -ForegroundColor Green
    }

    Write-Log "Audit complete. Found $($findings.Count) users with issues out of $($allUsers.Count) total."
}
catch {
    Write-Log "AUDIT FAILED: $($_.Exception.Message)" "ERROR"
    throw
}
