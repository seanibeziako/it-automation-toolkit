# IT Automation Toolkit

A comprehensive collection of PowerShell automation scripts designed for IT Help Desk, Desktop Support, and System Administration teams. These tools streamline common IT operations - from Active Directory user management to system diagnostics and automated alerting.

Built to demonstrate real-world IT automation skills and reduce manual overhead in enterprise environments.

---

## Modules

### Active Directory
| Script | Description |
|--------|-------------|
| `New-ADUserOnboard.ps1` | Automates new hire onboarding - creates AD account, assigns department security groups, provisions home folder, generates credentials document |
| `Remove-ADUserOffboard.ps1` | Secure employee offboarding - disables account, randomizes password, strips group memberships, moves to Disabled OU, backs up user data |
| `Get-ADUserAudit.ps1` | Security audit dashboard - identifies stale accounts, password policy violations, orphaned users, and privileged group memberships with a 0-100 risk score |

### System Diagnostics
| Script | Description |
|--------|-------------|
| `Get-SystemHealth.ps1` | Comprehensive health check - CPU, memory, disk, uptime, network adapters, event log errors, and critical services with color-coded PASS/WARN/FAIL output |
| `Test-NetworkDiagnostics.ps1` | Network troubleshooting suite - gateway reachability, DNS resolution, external connectivity, port availability, and latency measurements |

### Help Desk
| Script | Description |
|--------|-------------|
| `Get-SoftwareInventory.ps1` | Software audit tool - scans registry (32-bit and 64-bit), flags unauthorized applications, exports full inventory to CSV for compliance |
| `New-WorkstationSetup.ps1` | Automated workstation deployment - renames computer, joins domain, installs standard + department apps via winget, configures power settings, maps network drives |

### Automation
| Script | Description |
|--------|-------------|
| `Send-AlertNotification.ps1` | Automated email alerting for disk space, service failures, failed logins, high CPU, and custom events with HTML-formatted notifications |

---

## Quick Start

### Prerequisites
- Windows 10/11 or Windows Server 2016+
- PowerShell 5.1 or later
- Administrator privileges (for most scripts)
- Active Directory module (for AD scripts): `Install-WindowsFeature RSAT-AD-PowerShell`
- winget (for workstation setup)

### Installation
```powershell
# Clone the repository
git clone https://github.com/seanibeziako/it-automation-toolkit.git
cd it-automation-toolkit
```

### Usage Examples

**Onboard a new employee:**
```powershell
.\modules\ActiveDirectory\New-ADUserOnboard.ps1 `
    -FirstName "Jane" -LastName "Smith" `
    -Department "IT" -Title "Help Desk Analyst"
```

**Run a system health check:**
```powershell
.\modules\SystemDiagnostics\Get-SystemHealth.ps1
.\modules\SystemDiagnostics\Get-SystemHealth.ps1 -ExportPath ".\health-report.txt"
```

**Diagnose network issues:**
```powershell
.\modules\SystemDiagnostics\Test-NetworkDiagnostics.ps1
.\modules\SystemDiagnostics\Test-NetworkDiagnostics.ps1 -Targets @("fileserver", "10.0.0.1")
```

**Audit installed software:**
```powershell
.\modules\HelpDesk\Get-SoftwareInventory.ps1
.\modules\HelpDesk\Get-SoftwareInventory.ps1 -FlaggedSoftware @("TeamViewer", "AnyDesk", "uTorrent")
```

**Deploy a new workstation:**
```powershell
.\modules\HelpDesk\New-WorkstationSetup.ps1 `
    -ComputerName "WS-SALES-042" -Department "Sales" -UserName "jsmith"
```

**Set up disk space alerts:**
```powershell
.\modules\Automation\Send-AlertNotification.ps1 -AlertType DiskSpace -Threshold 10 -Recipients "it@contoso.com"
.\modules\Automation\Send-AlertNotification.ps1 -AlertType HighCPU -Threshold 85
```

**Run an AD security audit:**
```powershell
.\modules\ActiveDirectory\Get-ADUserAudit.ps1
.\modules\ActiveDirectory\Get-ADUserAudit.ps1 -InactiveDays 60 -ExportPath ".\audit-results.csv"
```

---

## Sample Output

### System Health Check
```
  =============================================
   SYSTEM HEALTH CHECK
   Target: WORKSTATION-01
   Time:   2026-02-07 10:30:15
  =============================================

   [PASS] CPU Usage : 23%
   [PASS] Memory : 6.2 / 16.0 GB (39%)
   [PASS] Disk C: : 89.4 GB free of 237.9 GB (38% free)
   [WARN] Disk D: : 12.1 GB free of 100.0 GB (12% free)
   [PASS] Uptime : 5d 12h 30m (last boot: 2026-02-02)

   [PASS] Network (Ethernet) : 1 Gbps - Up
   [WARN] Network (Wi-Fi) : Disconnected

   [WARN] Critical Events (24h) : 3 found
          14:22 - The application-specific permission settings do not grant...
          11:05 - The DNS Client Events service entered the stopped state...

   [PASS] Service: Windows Management Instrumentation : Running
   [PASS] Service: Windows Update : Running
   [PASS] Service: Windows Event Log : Running
   [PASS] Service: Print Spooler : Running
   [PASS] Service: Windows Time : Running

  =============================================
   Overall: REVIEW WARNINGS
   Pass: 8 | Warn: 3 | Fail: 0
  =============================================
```

### AD User Onboarding
```
  =============================================
   NEW USER ONBOARDING
   Jane Smith | IT | Help Desk Analyst
  =============================================

   [ OK ] Username generated: jsmith
   [ OK ] AD account created: jsmith
   [ OK ] Added to group: IT-Department
   [ OK ] Added to group: IT-HelpDesk
   [ OK ] Added to group: VPN-Users
   [ OK ] Home folder created: \\fileserver\users$\jsmith
   [ OK ] Credentials document saved

  =============================================
   ONBOARDING COMPLETE
   Username: jsmith
   Email:    jsmith@contoso.local
  =============================================
```

### Network Diagnostics
```
  =============================================
   NETWORK DIAGNOSTICS
   2026-02-07 10:35:22
  =============================================

   Adapter:  Ethernet
   IP:       10.0.1.45
   Gateway:  10.0.1.1
   DNS:      10.0.1.10, 10.0.1.11

   --- Gateway Reachability ---
   [OK] Default Gateway (10.0.1.1) : 1.2ms avg latency

   --- DNS Resolution ---
   [OK] DNS: google.com : 142.250.80.46
   [OK] DNS: microsoft.com : 20.70.246.20
   [OK] DNS: github.com : 140.82.121.4

   --- External Connectivity ---
   [OK] Google DNS (8.8.8.8) : 12.4ms
   [OK] Cloudflare DNS (1.1.1.1) : 8.1ms
   [OK] Microsoft (microsoft.com) : 22.7ms

   --- Common Port Tests ---
   [OK] HTTPS (google.com) : OPEN
   [OK] HTTP (google.com) : OPEN
   [OK] DNS (8.8.8.8:53) : OPEN

  =============================================
   ALL TESTS PASSED
   Passed: 10 / 10
  =============================================
```

---

## Project Structure
```
it-automation-toolkit/
    modules/
        ActiveDirectory/
            New-ADUserOnboard.ps1       # New hire provisioning
            Remove-ADUserOffboard.ps1   # Employee offboarding
            Get-ADUserAudit.ps1         # Security audit dashboard
        SystemDiagnostics/
            Get-SystemHealth.ps1        # System health check
            Test-NetworkDiagnostics.ps1 # Network troubleshooting
        HelpDesk/
            Get-SoftwareInventory.ps1   # Software compliance audit
            New-WorkstationSetup.ps1    # Workstation deployment
        Automation/
            Send-AlertNotification.ps1  # Automated email alerts
    docs/
        SETUP.md                        # Environment setup guide
        USAGE.md                        # Detailed usage documentation
    examples/
        sample-output/                  # Example script outputs
    logs/                               # Runtime logs (auto-generated)
    LICENSE
    README.md
```

## Design Principles

- **Verb-Noun naming** following PowerShell conventions (Get-, Set-, New-, Remove-, Test-, Send-)
- **CmdletBinding** on all scripts for -Verbose, -WhatIf, and -Confirm support
- **Comment-Based Help** with .SYNOPSIS, .DESCRIPTION, .PARAMETER, and .EXAMPLE blocks
- **Error handling** with try/catch blocks and fallback logging
- **Color-coded output** for quick visual parsing during live troubleshooting
- **Modular design** - each script is standalone with no cross-dependencies
- **Production-ready defaults** with configurable parameters for customization

---

## Technologies

- PowerShell 5.1+
- Windows Management Instrumentation (WMI/CIM)
- Active Directory Module (RSAT)
- Windows Event Log
- SMTP (Send-MailMessage)
- Windows Registry
- winget Package Manager

---

## Author

**Sean Ibeziako**
- Cybersecurity Student | IT Support Professional
- [Portfolio](https://seanibeziako.github.io)
- [LinkedIn](https://linkedin.com/in/seanibeziako)

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
