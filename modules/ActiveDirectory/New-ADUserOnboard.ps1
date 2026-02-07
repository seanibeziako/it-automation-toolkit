<#
.SYNOPSIS
    Automates new employee onboarding in Active Directory.

.DESCRIPTION
    Creates a new AD user account with standardized settings, adds to appropriate
    security groups based on department, creates home folder, and generates a
    welcome credentials document. Designed for help desk teams to streamline
    Day 1 provisioning.

.PARAMETER FirstName
    New employee's first name.

.PARAMETER LastName
    New employee's last name.

.PARAMETER Department
    Department name (e.g., Sales, Admin, Management, IT). Determines group membership.

.PARAMETER Title
    Job title for the new employee.

.PARAMETER Manager
    Manager's username (SamAccountName) in Active Directory.

.PARAMETER OU
    Organizational Unit path. Defaults to department-based OU.

.EXAMPLE
    .\New-ADUserOnboard.ps1 -FirstName "Jane" -LastName "Smith" -Department "Sales" -Title "Sales Rep" -Manager "jdoe"

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
    Requires: ActiveDirectory PowerShell module, Domain Admin or delegated permissions
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$FirstName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$LastName,

    [Parameter(Mandatory)]
    [ValidateSet("Sales", "Admin", "Management", "IT", "HR", "Finance")]
    [string]$Department,

    [Parameter(Mandatory)]
    [string]$Title,

    [Parameter()]
    [string]$Manager,

    [Parameter()]
    [string]$OU
)

# --- Configuration ---
$Domain = "contoso.local"
$HomeDrive = "H:"
$HomeShareRoot = "\\fileserver\homes$"
$LogPath = "$PSScriptRoot\..\..\logs\onboarding.log"

# Department-to-group mapping
$DepartmentGroups = @{
    "Sales"      = @("SG-Sales", "SG-CRM-Access", "SG-VPN-Users")
    "Admin"      = @("SG-Admin", "SG-SharePoint-Users")
    "Management" = @("SG-Management", "SG-Reports-Access", "SG-VPN-Users")
    "IT"         = @("SG-IT", "SG-Admin-Tools", "SG-VPN-Users", "SG-RemoteDesktop")
    "HR"         = @("SG-HR", "SG-Payroll-ReadOnly")
    "Finance"    = @("SG-Finance", "SG-Accounting-Access")
}

# Department-to-OU mapping
$DepartmentOUs = @{
    "Sales"      = "OU=Sales,OU=Users,DC=contoso,DC=local"
    "Admin"      = "OU=Admin,OU=Users,DC=contoso,DC=local"
    "Management" = "OU=Management,OU=Users,DC=contoso,DC=local"
    "IT"         = "OU=IT,OU=Users,DC=contoso,DC=local"
    "HR"         = "OU=HR,OU=Users,DC=contoso,DC=local"
    "Finance"    = "OU=Finance,OU=Users,DC=contoso,DC=local"
}

function Write-Log {
    param([string]$Message, [string]$Level = "INFO")
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $entry = "[$timestamp] [$Level] $Message"
    if (-not (Test-Path (Split-Path $LogPath -Parent))) {
        New-Item -ItemType Directory -Path (Split-Path $LogPath -Parent) -Force | Out-Null
    }
    Add-Content -Path $LogPath -Value $entry
    switch ($Level) {
        "ERROR"   { Write-Host $entry -ForegroundColor Red }
        "WARNING" { Write-Host $entry -ForegroundColor Yellow }
        "SUCCESS" { Write-Host $entry -ForegroundColor Green }
        default   { Write-Host $entry -ForegroundColor Cyan }
    }
}

function New-SecurePassword {
    $adjectives = @("Blue", "Red", "Fast", "Cool", "Bold", "Keen", "Safe", "True")
    $nouns = @("Tiger", "Eagle", "Storm", "River", "Cloud", "Stone", "Flame", "Shield")
    $adj = $adjectives | Get-Random
    $noun = $nouns | Get-Random
    $num = Get-Random -Minimum 100 -Maximum 999
    $special = @("!", "@", "#", "$") | Get-Random
    return "$adj$noun$num$special"
}

# --- Main Execution ---
try {
    Write-Log "Starting onboarding for $FirstName $LastName ($Department)"

    # Generate username (first initial + last name, lowercase)
    $Username = ("$($FirstName[0])$LastName").ToLower()
    $DisplayName = "$FirstName $LastName"
    $Email = "$Username@$Domain"
    $TargetOU = if ($OU) { $OU } else { $DepartmentOUs[$Department] }

    # Check if user already exists
    $existingUser = $null
    try { $existingUser = Get-ADUser -Identity $Username -ErrorAction Stop } catch {}

    if ($existingUser) {
        Write-Log "Username '$Username' already exists in AD. Appending number." "WARNING"
        $counter = 1
        do {
            $Username = ("$($FirstName[0])$LastName$counter").ToLower()
            $counter++
            try { $existingUser = Get-ADUser -Identity $Username -ErrorAction Stop } catch { $existingUser = $null }
        } while ($existingUser)
        $Email = "$Username@$Domain"
        Write-Log "Using alternate username: $Username"
    }

    # Generate temporary password
    $TempPassword = New-SecurePassword
    $SecurePass = ConvertTo-SecureString $TempPassword -AsPlainText -Force

    # Create AD User
    if ($PSCmdlet.ShouldProcess($Username, "Create AD User")) {
        $userParams = @{
            SamAccountName    = $Username
            UserPrincipalName = $Email
            Name              = $DisplayName
            GivenName         = $FirstName
            Surname           = $LastName
            DisplayName       = $DisplayName
            EmailAddress      = $Email
            Title             = $Title
            Department        = $Department
            Path              = $TargetOU
            AccountPassword   = $SecurePass
            Enabled           = $true
            ChangePasswordAtLogon = $true
            HomeDrive         = $HomeDrive
            HomeDirectory     = "$HomeShareRoot\$Username"
        }

        if ($Manager) {
            $userParams.Manager = $Manager
        }

        New-ADUser @userParams
        Write-Log "AD user '$Username' created successfully" "SUCCESS"
    }

    # Add to department security groups
    $groups = $DepartmentGroups[$Department]
    foreach ($group in $groups) {
        try {
            Add-ADGroupMember -Identity $group -Members $Username
            Write-Log "Added '$Username' to group: $group" "SUCCESS"
        }
        catch {
            Write-Log "Could not add to group '$group': $($_.Exception.Message)" "WARNING"
        }
    }

    # Create home folder
    $homePath = "$HomeShareRoot\$Username"
    if (-not (Test-Path $homePath)) {
        New-Item -ItemType Directory -Path $homePath -Force | Out-Null
        Write-Log "Home folder created: $homePath" "SUCCESS"
    }

    # Generate credentials document
    $credDoc = @"
================================================
   NEW EMPLOYEE CREDENTIALS
   Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm")
================================================

Employee:     $DisplayName
Username:     $Username
Email:        $Email
Department:   $Department
Title:        $Title

Temporary Password: $TempPassword
(User must change password at first login)

Home Drive:   $HomeDrive -> $homePath
Security Groups: $($groups -join ", ")
================================================
CONFIDENTIAL - Deliver to employee securely.
Destroy this document after delivery.
================================================
"@

    $credPath = "$PSScriptRoot\..\..\examples\sample-output\$Username-credentials.txt"
    $credDoc | Out-File -FilePath $credPath -Encoding UTF8
    Write-Log "Credentials document saved: $credPath" "SUCCESS"

    # Summary
    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host "  ONBOARDING COMPLETE" -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green
    Write-Host "  User:       $DisplayName"
    Write-Host "  Username:   $Username"
    Write-Host "  Email:      $Email"
    Write-Host "  Department: $Department"
    Write-Host "  Groups:     $($groups -join ', ')"
    Write-Host "  Home Drive: $homePath"
    Write-Host "========================================`n" -ForegroundColor Green

    Write-Log "Onboarding completed successfully for $DisplayName"
}
catch {
    Write-Log "ONBOARDING FAILED: $($_.Exception.Message)" "ERROR"
    throw
}
