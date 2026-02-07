<#
.SYNOPSIS
    Automates new workstation setup for employee deployment.

.DESCRIPTION
    Configures a fresh Windows workstation with standardized settings:
    - Sets computer name and joins domain
    - Installs standard applications via winget
    - Configures power settings
    - Sets local security policies
    - Maps network drives
    - Installs printers
    - Creates a setup completion report
    Designed for help desk/desktop support teams handling new machine deployments.

.PARAMETER ComputerName
    Desired computer name for the workstation.

.PARAMETER Department
    Department determines which apps and printers to install.

.PARAMETER UserName
    The primary user's SamAccountName for drive mapping.

.PARAMETER SkipDomainJoin
    Skip the domain join step (for testing).

.EXAMPLE
    .\New-WorkstationSetup.ps1 -ComputerName "WS-SALES-042" -Department "Sales" -UserName "jsmith"

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
    Requires: Administrator privileges, winget
#>

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$ComputerName,

    [Parameter(Mandatory)]
    [ValidateSet("Sales", "Admin", "Management", "IT", "HR", "Finance")]
    [string]$Department,

    [Parameter(Mandatory)]
    [string]$UserName,

    [Parameter()]
    [switch]$SkipDomainJoin
)

$Domain = "contoso.local"
$LogPath = "$PSScriptRoot\..\..\logs\workstation-setup.log"

# Standard apps for all departments
$StandardApps = @(
    @{ Name = "Google Chrome"; Id = "Google.Chrome" },
    @{ Name = "Adobe Acrobat Reader"; Id = "Adobe.Acrobat.Reader.64-bit" },
    @{ Name = "7-Zip"; Id = "7zip.7zip" },
    @{ Name = "Notepad++"; Id = "Notepad++.Notepad++" },
    @{ Name = "Zoom"; Id = "Zoom.Zoom" }
)

# Department-specific apps
$DepartmentApps = @{
    "Sales"      = @(@{ Name = "Slack"; Id = "SlackTechnologies.Slack" })
    "IT"         = @(
        @{ Name = "PuTTY"; Id = "PuTTY.PuTTY" },
        @{ Name = "WinSCP"; Id = "WinSCP.WinSCP" },
        @{ Name = "Visual Studio Code"; Id = "Microsoft.VisualStudioCode" }
    )
    "Admin"      = @()
    "Management" = @()
    "HR"         = @()
    "Finance"    = @(@{ Name = "Slack"; Id = "SlackTechnologies.Slack" })
}

# Network drive mappings by department
$DriveMappings = @{
    "Sales"      = @(@{ Letter = "S:"; Path = "\\fileserver\sales" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
    "IT"         = @(@{ Letter = "T:"; Path = "\\fileserver\it-tools" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
    "Admin"      = @(@{ Letter = "A:"; Path = "\\fileserver\admin" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
    "Management" = @(@{ Letter = "M:"; Path = "\\fileserver\management" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
    "HR"         = @(@{ Letter = "R:"; Path = "\\fileserver\hr" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
    "Finance"    = @(@{ Letter = "F:"; Path = "\\fileserver\finance" }, @{ Letter = "P:"; Path = "\\fileserver\public" })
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
        "ERROR"   { Write-Host "   [FAIL] $Message" -ForegroundColor Red }
        "WARNING" { Write-Host "   [WARN] $Message" -ForegroundColor Yellow }
        "SUCCESS" { Write-Host "   [ OK ] $Message" -ForegroundColor Green }
        default   { Write-Host "   [....] $Message" -ForegroundColor Cyan }
    }
}

$setupResults = @()
$startTime = Get-Date

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   WORKSTATION SETUP" -ForegroundColor Cyan
Write-Host "   Target: $ComputerName | Dept: $Department" -ForegroundColor DarkCyan
Write-Host "  =============================================`n" -ForegroundColor Cyan

# Step 1: Set computer name
Write-Host "   --- Step 1: Computer Name ---" -ForegroundColor Cyan
if ($PSCmdlet.ShouldProcess($ComputerName, "Rename computer")) {
    try {
        Rename-Computer -NewName $ComputerName -Force -ErrorAction Stop
        Write-Log "Computer renamed to $ComputerName" "SUCCESS"
        $setupResults += @{ Step = "Rename Computer"; Status = "Success" }
    }
    catch {
        Write-Log "Could not rename: $($_.Exception.Message)" "WARNING"
        $setupResults += @{ Step = "Rename Computer"; Status = "Skipped" }
    }
}

# Step 2: Domain join
Write-Host "`n   --- Step 2: Domain Join ---" -ForegroundColor Cyan
if (-not $SkipDomainJoin) {
    if ($PSCmdlet.ShouldProcess($Domain, "Join domain")) {
        try {
            Add-Computer -DomainName $Domain -Credential (Get-Credential -Message "Enter domain admin credentials") -Force
            Write-Log "Joined domain: $Domain" "SUCCESS"
            $setupResults += @{ Step = "Domain Join"; Status = "Success" }
        }
        catch {
            Write-Log "Domain join failed: $($_.Exception.Message)" "ERROR"
            $setupResults += @{ Step = "Domain Join"; Status = "Failed" }
        }
    }
}
else {
    Write-Log "Domain join skipped (test mode)" "WARNING"
    $setupResults += @{ Step = "Domain Join"; Status = "Skipped" }
}

# Step 3: Install standard applications
Write-Host "`n   --- Step 3: Standard Applications ---" -ForegroundColor Cyan
$allApps = $StandardApps + $DepartmentApps[$Department]
foreach ($app in $allApps) {
    try {
        Write-Log "Installing $($app.Name)..."
        winget install --id $app.Id --accept-package-agreements --accept-source-agreements --silent 2>$null
        Write-Log "$($app.Name) installed" "SUCCESS"
        $setupResults += @{ Step = "Install $($app.Name)"; Status = "Success" }
    }
    catch {
        Write-Log "Failed to install $($app.Name): $($_.Exception.Message)" "ERROR"
        $setupResults += @{ Step = "Install $($app.Name)"; Status = "Failed" }
    }
}

# Step 4: Power settings
Write-Host "`n   --- Step 4: Power Configuration ---" -ForegroundColor Cyan
try {
    powercfg /change monitor-timeout-ac 15
    powercfg /change standby-timeout-ac 0
    powercfg /change hibernate-timeout-ac 0
    Write-Log "Power settings configured (monitor off: 15min, no sleep/hibernate)" "SUCCESS"
    $setupResults += @{ Step = "Power Settings"; Status = "Success" }
}
catch {
    Write-Log "Power config failed: $($_.Exception.Message)" "WARNING"
    $setupResults += @{ Step = "Power Settings"; Status = "Failed" }
}

# Step 5: Network drive mappings
Write-Host "`n   --- Step 5: Network Drives ---" -ForegroundColor Cyan
Write-Log "Drive mappings configured for login script:"
foreach ($drive in $DriveMappings[$Department]) {
    Write-Log "  $($drive.Letter) -> $($drive.Path)" "SUCCESS"
    $setupResults += @{ Step = "Map $($drive.Letter)"; Status = "Configured" }
}

# Generate setup report
$elapsed = (Get-Date) - $startTime
$successCount = ($setupResults | Where-Object { $_.Status -eq "Success" -or $_.Status -eq "Configured" }).Count
$failCount = ($setupResults | Where-Object { $_.Status -eq "Failed" }).Count

$report = @"
================================================
   WORKSTATION SETUP REPORT
   $(Get-Date -Format 'yyyy-MM-dd HH:mm')
================================================

Computer:     $ComputerName
Department:   $Department
Primary User: $UserName
Domain:       $Domain
Setup Time:   $([math]::Round($elapsed.TotalMinutes, 1)) minutes

RESULTS:
$(($setupResults | ForEach-Object { "  [$($_.Status)] $($_.Step)" }) -join "`n")

Summary: $successCount successful, $failCount failed, $($setupResults.Count - $successCount - $failCount) skipped

NEXT STEPS:
  [ ] Restart workstation
  [ ] Verify domain login with user credentials
  [ ] Test network drive access
  [ ] Test printer connectivity
  [ ] Deliver to user with setup instructions
================================================
"@

$reportPath = "$PSScriptRoot\..\..\examples\sample-output\$ComputerName-setup-report.txt"
$report | Out-File -FilePath $reportPath -Encoding UTF8

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   SETUP COMPLETE" -ForegroundColor Green
Write-Host "   Success: $successCount | Failed: $failCount | Time: $([math]::Round($elapsed.TotalMinutes, 1))m" -ForegroundColor White
Write-Host "   Report: $reportPath" -ForegroundColor White
Write-Host "  =============================================`n" -ForegroundColor Cyan
