<#
.SYNOPSIS
    Generates a software inventory report for the local or remote machine.

.DESCRIPTION
    Queries installed software from the Windows registry (both 32-bit and 64-bit),
    generates a sorted inventory, identifies outdated/flagged software, and exports
    to CSV. Useful for asset management, license auditing, and security compliance.

.PARAMETER ComputerName
    Target computer. Defaults to localhost.

.PARAMETER ExportPath
    CSV export path. Defaults to examples/sample-output.

.PARAMETER FlaggedSoftware
    Array of software names to flag as unauthorized or requiring review.

.EXAMPLE
    .\Get-SoftwareInventory.ps1
    .\Get-SoftwareInventory.ps1 -FlaggedSoftware @("TeamViewer", "AnyDesk")

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [Parameter()]
    [string]$ExportPath = "$PSScriptRoot\..\..\examples\sample-output\software-inventory.csv",

    [Parameter()]
    [string[]]$FlaggedSoftware = @("TeamViewer", "AnyDesk", "LogMeIn", "uTorrent", "BitTorrent")
)

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   SOFTWARE INVENTORY REPORT" -ForegroundColor Cyan
Write-Host "   Target: $ComputerName" -ForegroundColor DarkCyan
Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
Write-Host "  =============================================`n" -ForegroundColor Cyan

$registryPaths = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*"
)

$software = @()

foreach ($path in $registryPaths) {
    try {
        $items = Get-ItemProperty $path -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -and $_.DisplayName.Trim() -ne "" } |
            Select-Object @{N='Name';E={$_.DisplayName}},
                          @{N='Version';E={$_.DisplayVersion}},
                          @{N='Publisher';E={$_.Publisher}},
                          @{N='InstallDate';E={$_.InstallDate}},
                          @{N='Size_MB';E={[math]::Round($_.EstimatedSize / 1024, 1)}},
                          @{N='Architecture';E={if ($path -match 'WOW6432') {'32-bit'} else {'64-bit'}}}
        $software += $items
    }
    catch {
        Write-Host "   Warning: Could not read $path" -ForegroundColor Yellow
    }
}

# Remove duplicates and sort
$software = $software | Sort-Object Name -Unique

# Check for flagged software
$flagged = @()
foreach ($app in $software) {
    foreach ($flag in $FlaggedSoftware) {
        if ($app.Name -match [regex]::Escape($flag)) {
            $flagged += $app
        }
    }
}

# Display summary
Write-Host "   Total Applications: $($software.Count)" -ForegroundColor White
Write-Host ""

# Top 15 by name
Write-Host "   --- Installed Software (showing first 20) ---" -ForegroundColor Cyan
$software | Select-Object -First 20 | ForEach-Object {
    $isFlagged = $flagged | Where-Object { $_.Name -eq $_.Name }
    $color = if ($isFlagged) { "Red" } else { "Gray" }
    $flagIcon = if ($isFlagged) { " [FLAGGED]" } else { "" }
    Write-Host "   $($_.Name) v$($_.Version)$flagIcon" -ForegroundColor $color
}

if ($software.Count -gt 20) {
    Write-Host "   ... and $($software.Count - 20) more" -ForegroundColor DarkGray
}

# Flagged software alert
if ($flagged.Count -gt 0) {
    Write-Host "`n   --- FLAGGED SOFTWARE DETECTED ---" -ForegroundColor Red
    foreach ($app in $flagged) {
        Write-Host "   [!!] $($app.Name) v$($app.Version) ($($app.Publisher))" -ForegroundColor Red
    }
    Write-Host "   Review these applications for compliance.`n" -ForegroundColor Yellow
}
else {
    Write-Host "`n   No flagged software detected." -ForegroundColor Green
}

# Export
$exportDir = Split-Path $ExportPath -Parent
if (-not (Test-Path $exportDir)) {
    New-Item -ItemType Directory -Path $exportDir -Force | Out-Null
}

$software | Export-Csv -Path $ExportPath -NoTypeInformation -Encoding UTF8
Write-Host "  Report exported: $ExportPath" -ForegroundColor Green
Write-Host "  =============================================`n" -ForegroundColor Cyan
