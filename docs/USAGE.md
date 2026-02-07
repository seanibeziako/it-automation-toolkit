# Detailed Usage Guide

## Active Directory Module

### New-ADUserOnboard.ps1

Creates a fully provisioned Active Directory user account with department-based group assignments, home folder, and credentials documentation.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| FirstName | Yes | - | Employee's first name |
| LastName | Yes | - | Employee's last name |
| Department | Yes | - | One of: IT, Sales, Admin, Management, HR, Finance |
| Title | Yes | - | Job title |
| Manager | No | - | Manager's SamAccountName |
| SkipHomeFolderCreation | No | false | Skip network home folder creation |

**Examples:**
```powershell
# Standard onboarding
.\New-ADUserOnboard.ps1 -FirstName "Jane" -LastName "Smith" -Department "IT" -Title "Help Desk Analyst"

# With manager specified
.\New-ADUserOnboard.ps1 -FirstName "John" -LastName "Doe" -Department "Sales" -Title "Account Executive" -Manager "mwilson"

# Preview mode (WhatIf)
.\New-ADUserOnboard.ps1 -FirstName "Test" -LastName "User" -Department "HR" -Title "Recruiter" -WhatIf
```

**What it does:**
1. Generates a unique username (first initial + last name)
2. Creates the AD account with standard attributes
3. Adds user to department security groups
4. Creates a network home folder with proper ACLs
5. Generates a credentials handoff document for the employee

---

### Remove-ADUserOffboard.ps1

Securely disables and cleans up a departing employee's Active Directory account.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| SamAccountName | Yes | - | Username to offboard |
| SkipBackup | No | false | Skip home folder backup |
| Reason | No | - | Reason for offboarding |

**Examples:**
```powershell
# Standard offboarding
.\Remove-ADUserOffboard.ps1 -SamAccountName "jsmith"

# With reason logged
.\Remove-ADUserOffboard.ps1 -SamAccountName "jdoe" -Reason "Voluntary resignation"
```

**What it does:**
1. Disables the AD account
2. Randomizes the password
3. Removes all security group memberships (logged)
4. Moves account to "Disabled Users" OU
5. Backs up home folder contents
6. Generates offboarding report with manual follow-up checklist

---

### Get-ADUserAudit.ps1

Performs a security audit of Active Directory user accounts and generates a risk score.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| InactiveDays | No | 90 | Days threshold for inactive accounts |
| ExportPath | No | auto | CSV export path |

**Examples:**
```powershell
# Default audit
.\Get-ADUserAudit.ps1

# Custom inactive threshold
.\Get-ADUserAudit.ps1 -InactiveDays 60

# Export results
.\Get-ADUserAudit.ps1 -ExportPath "C:\Reports\ad-audit.csv"
```

**Checks performed:**
- Accounts with "Password Never Expires" enabled
- Accounts inactive for 90+ days (configurable)
- Users with no manager assigned
- Members of privileged groups (Domain Admins, Enterprise Admins, Schema Admins)
- Calculates overall risk score (0-100)

---

## System Diagnostics Module

### Get-SystemHealth.ps1

Comprehensive system health dashboard with color-coded pass/warn/fail indicators.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| ComputerName | No | localhost | Target computer |
| ExportPath | No | - | Export report to text file |

**Checks performed:**
- CPU usage (PASS < 70%, WARN < 90%, FAIL >= 90%)
- Memory utilization (PASS < 75%, WARN < 90%, FAIL >= 90%)
- Disk space per volume (PASS > 20% free, WARN > 10%, FAIL <= 10%)
- System uptime (PASS < 30 days, WARN < 60 days, FAIL >= 60 days)
- Network adapter status
- Critical event log entries (last 24 hours)
- Key Windows services (WMI, Windows Update, Event Log, Spooler, Time)

---

### Test-NetworkDiagnostics.ps1

Network connectivity troubleshooting suite for help desk technicians.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| Targets | No | - | Custom hostnames/IPs to test |

**Tests performed:**
1. Local network configuration display (IP, gateway, DNS)
2. Default gateway ping with latency measurement
3. DNS resolution (google.com, microsoft.com, github.com)
4. External connectivity (Google DNS, Cloudflare DNS, Microsoft)
5. Port checks (HTTP/80, HTTPS/443, DNS/53)
6. Custom target testing (if provided)

---

## Help Desk Module

### Get-SoftwareInventory.ps1

Scans installed software and flags unauthorized applications.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| ComputerName | No | localhost | Target computer |
| ExportPath | No | auto | CSV export path |
| FlaggedSoftware | No | TeamViewer, AnyDesk, etc. | Software names to flag |

**What it does:**
1. Reads both 32-bit and 64-bit registry uninstall keys
2. Deduplicates and sorts by application name
3. Flags unauthorized/review-required software
4. Exports full inventory to CSV

---

### New-WorkstationSetup.ps1

Automates fresh workstation deployment for new employees.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| ComputerName | Yes | - | Target computer name |
| Department | Yes | - | Department (determines apps and drives) |
| UserName | Yes | - | Primary user's SamAccountName |
| SkipDomainJoin | No | false | Skip domain join (for testing) |

**Setup steps:**
1. Rename computer
2. Join domain (with credential prompt)
3. Install standard apps (Chrome, Acrobat Reader, 7-Zip, Notepad++, Zoom)
4. Install department-specific apps
5. Configure power settings (monitor off 15min, no sleep/hibernate)
6. Configure network drive mappings
7. Generate setup completion report

---

## Automation Module

### Send-AlertNotification.ps1

Sends HTML-formatted email alerts for common IT monitoring scenarios.

**Parameters:**
| Parameter | Required | Default | Description |
|-----------|----------|---------|-------------|
| AlertType | Yes | - | DiskSpace, ServiceDown, FailedLogins, HighCPU, Custom |
| Threshold | No | 10 | Alert threshold value |
| SmtpServer | No | smtp.contoso.local | SMTP server |
| Recipients | No | it-alerts@contoso.local | Email recipients |
| Sender | No | monitoring@contoso.local | Sender address |
| CustomMessage | No | - | Message for Custom alert type |

**Alert types:**
- **DiskSpace** - Alerts when any drive falls below threshold % free
- **ServiceDown** - Checks critical Windows services and alerts on failures
- **FailedLogins** - Alerts when failed login count exceeds threshold in 24 hours
- **HighCPU** - Alerts when CPU usage exceeds threshold, includes top 5 processes
- **Custom** - Sends a custom alert message

**Scheduling with Task Scheduler:**
```powershell
# Create a scheduled task to check disk space every hour
$action = New-ScheduledTaskAction -Execute "PowerShell.exe" `
    -Argument "-File C:\Scripts\Send-AlertNotification.ps1 -AlertType DiskSpace -Threshold 10"
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName "DiskSpaceAlert" -Action $action -Trigger $trigger -RunLevel Highest
```
