# Environment Setup Guide

## Prerequisites

### Operating System
- Windows 10/11 Pro or Enterprise
- Windows Server 2016, 2019, or 2022

### PowerShell
- PowerShell 5.1 (included with Windows 10/11)
- PowerShell 7+ also supported

### Required Windows Features

**For Active Directory scripts:**
```powershell
# Install RSAT Active Directory tools (Windows 10/11)
Add-WindowsCapability -Online -Name Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0

# Or on Windows Server
Install-WindowsFeature RSAT-AD-PowerShell
```

**For workstation setup:**
- winget (Windows Package Manager) - included with Windows 11 and recent Windows 10 builds
- Verify: `winget --version`

### Permissions
- Most scripts require **local Administrator** privileges
- Active Directory scripts require **Domain Admin** or delegated OU permissions
- Alert scripts require access to an SMTP relay

---

## Installation

```powershell
# Clone the repository
git clone https://github.com/seanibeziako/it-automation-toolkit.git

# Navigate to the toolkit
cd it-automation-toolkit

# Verify scripts are accessible
Get-ChildItem -Path .\modules -Recurse -Filter *.ps1
```

## Execution Policy

If scripts are blocked, adjust the execution policy:
```powershell
# For current user only (recommended)
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser

# Verify
Get-ExecutionPolicy -List
```

## Configuration

### SMTP Settings (for Send-AlertNotification.ps1)
Update the default SMTP parameters in the script or pass them at runtime:
```powershell
.\Send-AlertNotification.ps1 -AlertType DiskSpace `
    -SmtpServer "smtp.yourcompany.com" `
    -Sender "monitoring@yourcompany.com" `
    -Recipients "it-team@yourcompany.com"
```

### Domain Settings (for AD and Workstation scripts)
Update the `$Domain` variable in the script or your environment:
- `New-ADUserOnboard.ps1` - Line 53: `$Domain`
- `New-WorkstationSetup.ps1` - Line 53: `$Domain`

### Network Drive Mappings (for New-WorkstationSetup.ps1)
Edit the `$DriveMappings` hashtable to match your file server paths:
```powershell
$DriveMappings = @{
    "Sales" = @(@{ Letter = "S:"; Path = "\\yourserver\sales" })
    # Add your departments...
}
```

---

## Verification

Run a quick test with the system diagnostics (no AD or special config needed):
```powershell
# System health check
.\modules\SystemDiagnostics\Get-SystemHealth.ps1

# Network diagnostics
.\modules\SystemDiagnostics\Test-NetworkDiagnostics.ps1
```

If both scripts produce color-coded output, the toolkit is ready.
