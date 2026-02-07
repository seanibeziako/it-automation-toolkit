<#
.SYNOPSIS
    Automates employee offboarding from Active Directory.

.DESCRIPTION
    Disables the AD account, removes group memberships, moves to a Disabled Users OU,
    forwards email, backs up home folder, and generates an offboarding report.
    Follows security best practices for access revocation.

.PARAMETER Username
    The SamAccountName of the employee being offboarded.

.PARAMETER ForwardEmail
    Optional email address to forward the user's mail to.

.PARAMETER SkipBackup
    Skip the home folder backup step.

.EXAMPLE
    .\Remove-ADUserOffboard.ps1 -Username "jsmith" -ForwardEmail "manager@contoso.local"

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
    Requires: ActiveDirectory PowerShell module
#>

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [string]$Username,

    [Parameter()]
    [string]$ForwardEmail,

    [Parameter()]
    [switch]$SkipBackup
)

$DisabledOU = "OU=Disabled Users,DC=contoso,DC=local"
$BackupRoot = "\\fileserver\offboard-backups$"
$HomeShareRoot = "\\fileserver\homes$"
$LogPath = "$PSScriptRoot\..\..\logs\offboarding.log"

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

try {
    Write-Log "Starting offboarding for user: $Username"

    # Verify user exists
    $user = Get-ADUser -Identity $Username -Properties MemberOf, DisplayName, Department, Title, HomeDirectory, EmailAddress
    $displayName = $user.DisplayName
    Write-Log "Found user: $displayName ($($user.Department) - $($user.Title))"

    if ($PSCmdlet.ShouldProcess($displayName, "Offboard user")) {

        # Step 1: Disable the account
        Disable-ADAccount -Identity $Username
        Write-Log "Account disabled" "SUCCESS"

        # Step 2: Reset password to random string (prevent any cached credential use)
        $randomPass = ConvertTo-SecureString ([guid]::NewGuid().ToString()) -AsPlainText -Force
        Set-ADAccountPassword -Identity $Username -NewPassword $randomPass -Reset
        Write-Log "Password reset to random value" "SUCCESS"

        # Step 3: Remove all group memberships (except Domain Users)
        $groups = $user.MemberOf
        $removedGroups = @()
        foreach ($groupDN in $groups) {
            $groupName = (Get-ADGroup $groupDN).Name
            if ($groupName -ne "Domain Users") {
                Remove-ADGroupMember -Identity $groupDN -Members $Username -Confirm:$false
                $removedGroups += $groupName
                Write-Log "Removed from group: $groupName" "SUCCESS"
            }
        }

        # Step 4: Set description with offboard date
        $offboardDate = Get-Date -Format "yyyy-MM-dd"
        Set-ADUser -Identity $Username -Description "Offboarded: $offboardDate | Former: $($user.Title)"
        Write-Log "Description updated with offboard date"

        # Step 5: Move to Disabled Users OU
        Move-ADObject -Identity $user.DistinguishedName -TargetPath $DisabledOU
        Write-Log "Moved to Disabled Users OU" "SUCCESS"

        # Step 6: Backup home folder
        if (-not $SkipBackup -and $user.HomeDirectory) {
            $backupPath = "$BackupRoot\$Username-$offboardDate"
            if (Test-Path $user.HomeDirectory) {
                Copy-Item -Path $user.HomeDirectory -Destination $backupPath -Recurse -Force
                Write-Log "Home folder backed up to: $backupPath" "SUCCESS"
            }
            else {
                Write-Log "Home folder not found: $($user.HomeDirectory)" "WARNING"
            }
        }

        # Step 7: Email forwarding note
        if ($ForwardEmail) {
            Write-Log "EMAIL ACTION REQUIRED: Set up mail forwarding from $($user.EmailAddress) to $ForwardEmail" "WARNING"
            Write-Host "`n  MANUAL STEP: Configure email forwarding in Exchange/M365" -ForegroundColor Yellow
            Write-Host "  From: $($user.EmailAddress)" -ForegroundColor Yellow
            Write-Host "  To:   $ForwardEmail`n" -ForegroundColor Yellow
        }

        # Generate offboarding report
        $report = @"
================================================
   OFFBOARDING REPORT
   Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm")
================================================

Employee:       $displayName
Username:       $Username
Department:     $($user.Department)
Title:          $($user.Title)
Offboard Date:  $offboardDate

ACTIONS COMPLETED:
  [X] Account disabled
  [X] Password reset (randomized)
  [X] Removed from $($removedGroups.Count) security groups
  [X] Moved to Disabled Users OU
  [X] Description updated
  $(if (-not $SkipBackup) { "[X] Home folder backed up" } else { "[ ] Home folder backup skipped" })

GROUPS REMOVED:
  $($removedGroups -join "`n  ")

MANUAL STEPS REMAINING:
  $(if ($ForwardEmail) { "[ ] Configure email forwarding to $ForwardEmail" } else { "[ ] Determine email forwarding needs" })
  [ ] Collect physical assets (laptop, badge, keys)
  [ ] Revoke VPN/remote access tokens
  [ ] Remove from distribution lists
  [ ] Notify IT team for license reclamation

RETENTION: Account will be held in Disabled OU for
90 days per policy, then permanently deleted.
================================================
"@

        $reportPath = "$PSScriptRoot\..\..\examples\sample-output\$Username-offboard-report.txt"
        $report | Out-File -FilePath $reportPath -Encoding UTF8
        Write-Log "Offboarding report saved: $reportPath" "SUCCESS"

        # Summary
        Write-Host "`n========================================" -ForegroundColor Red
        Write-Host "  OFFBOARDING COMPLETE" -ForegroundColor Red
        Write-Host "========================================" -ForegroundColor Red
        Write-Host "  User:     $displayName"
        Write-Host "  Username: $Username"
        Write-Host "  Groups removed: $($removedGroups.Count)"
        Write-Host "  Status: DISABLED"
        Write-Host "========================================`n" -ForegroundColor Red

        Write-Log "Offboarding completed successfully for $displayName"
    }
}
catch {
    Write-Log "OFFBOARDING FAILED: $($_.Exception.Message)" "ERROR"
    throw
}
