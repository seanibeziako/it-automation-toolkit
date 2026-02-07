<#
.SYNOPSIS
    Runs a suite of network connectivity and DNS diagnostics.

.DESCRIPTION
    Tests connectivity to internal and external targets, validates DNS resolution,
    checks default gateway reachability, measures latency, and verifies common
    port availability. Designed for help desk technicians to quickly identify
    network issues.

.PARAMETER Targets
    Array of hostnames or IPs to test. Defaults to common internal/external targets.

.EXAMPLE
    .\Test-NetworkDiagnostics.ps1
    .\Test-NetworkDiagnostics.ps1 -Targets @("server01", "10.0.0.1", "google.com")

.NOTES
    Author: Sean Ibeziako
    Version: 1.0
#>

[CmdletBinding()]
param(
    [Parameter()]
    [string[]]$Targets
)

function Write-Result {
    param([string]$Test, [string]$Result, [bool]$Success)
    $icon = if ($Success) { "[OK]" } else { "[!!]" }
    $color = if ($Success) { "Green" } else { "Red" }
    Write-Host "   $icon " -ForegroundColor $color -NoNewline
    Write-Host "$Test : " -NoNewline -ForegroundColor White
    Write-Host $Result -ForegroundColor $color
}

Write-Host "`n  =============================================" -ForegroundColor Cyan
Write-Host "   NETWORK DIAGNOSTICS" -ForegroundColor Cyan
Write-Host "   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
Write-Host "  =============================================`n" -ForegroundColor Cyan

$passCount = 0
$failCount = 0

# --- Local Network Config ---
Write-Host "   --- Network Configuration ---" -ForegroundColor Cyan
try {
    $adapters = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway }
    foreach ($adapter in $adapters) {
        $ip = $adapter.IPv4Address.IPAddress
        $gateway = $adapter.IPv4DefaultGateway.NextHop
        $dns = ($adapter.DNSServer | Where-Object { $_.AddressFamily -eq 2 }).ServerAddresses -join ", "
        Write-Host "   Adapter:  $($adapter.InterfaceAlias)" -ForegroundColor White
        Write-Host "   IP:       $ip" -ForegroundColor Gray
        Write-Host "   Gateway:  $gateway" -ForegroundColor Gray
        Write-Host "   DNS:      $dns" -ForegroundColor Gray
        Write-Host ""
    }
}
catch {
    Write-Host "   Could not retrieve network configuration" -ForegroundColor Yellow
}

# --- Gateway Ping ---
Write-Host "   --- Gateway Reachability ---" -ForegroundColor Cyan
try {
    $gateway = (Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway }).IPv4DefaultGateway.NextHop | Select-Object -First 1
    if ($gateway) {
        $ping = Test-Connection -ComputerName $gateway -Count 3 -ErrorAction Stop
        $avgMs = [math]::Round(($ping | Measure-Object -Property Latency -Average).Average, 1)
        Write-Result "Default Gateway ($gateway)" "${avgMs}ms avg latency" $true
        $passCount++
    }
}
catch {
    Write-Result "Default Gateway" "UNREACHABLE" $false
    $failCount++
}

# --- DNS Resolution ---
Write-Host "`n   --- DNS Resolution ---" -ForegroundColor Cyan
$dnsTargets = @("google.com", "microsoft.com", "github.com")
foreach ($target in $dnsTargets) {
    try {
        $resolved = Resolve-DnsName -Name $target -Type A -ErrorAction Stop | Select-Object -First 1
        Write-Result "DNS: $target" "$($resolved.IPAddress)" $true
        $passCount++
    }
    catch {
        Write-Result "DNS: $target" "FAILED TO RESOLVE" $false
        $failCount++
    }
}

# --- External Connectivity ---
Write-Host "`n   --- External Connectivity ---" -ForegroundColor Cyan
$externalTargets = @(
    @{ Name = "Google DNS"; Target = "8.8.8.8" },
    @{ Name = "Cloudflare DNS"; Target = "1.1.1.1" },
    @{ Name = "Microsoft"; Target = "microsoft.com" }
)

foreach ($ext in $externalTargets) {
    try {
        $ping = Test-Connection -ComputerName $ext.Target -Count 2 -ErrorAction Stop
        $avgMs = [math]::Round(($ping | Measure-Object -Property Latency -Average).Average, 1)
        Write-Result "$($ext.Name) ($($ext.Target))" "${avgMs}ms" $true
        $passCount++
    }
    catch {
        Write-Result "$($ext.Name) ($($ext.Target))" "UNREACHABLE" $false
        $failCount++
    }
}

# --- Port Checks ---
Write-Host "`n   --- Common Port Tests ---" -ForegroundColor Cyan
$portTests = @(
    @{ Host = "google.com"; Port = 443; Name = "HTTPS (google.com)" },
    @{ Host = "google.com"; Port = 80; Name = "HTTP (google.com)" },
    @{ Host = "8.8.8.8"; Port = 53; Name = "DNS (8.8.8.8:53)" }
)

foreach ($test in $portTests) {
    try {
        $tcpTest = Test-NetConnection -ComputerName $test.Host -Port $test.Port -WarningAction SilentlyContinue
        $success = $tcpTest.TcpTestSucceeded
        Write-Result "$($test.Name)" $(if ($success) { "OPEN" } else { "BLOCKED/CLOSED" }) $success
        if ($success) { $passCount++ } else { $failCount++ }
    }
    catch {
        Write-Result "$($test.Name)" "TEST FAILED" $false
        $failCount++
    }
}

# --- Custom Targets ---
if ($Targets) {
    Write-Host "`n   --- Custom Targets ---" -ForegroundColor Cyan
    foreach ($target in $Targets) {
        try {
            $ping = Test-Connection -ComputerName $target -Count 2 -ErrorAction Stop
            $avgMs = [math]::Round(($ping | Measure-Object -Property Latency -Average).Average, 1)
            Write-Result "$target" "${avgMs}ms" $true
            $passCount++
        }
        catch {
            Write-Result "$target" "UNREACHABLE" $false
            $failCount++
        }
    }
}

# --- Summary ---
Write-Host "`n  =============================================" -ForegroundColor Cyan
$totalTests = $passCount + $failCount
$overallColor = if ($failCount -eq 0) { "Green" } elseif ($failCount -le 2) { "Yellow" } else { "Red" }
$overallStatus = if ($failCount -eq 0) { "ALL TESTS PASSED" } elseif ($failCount -le 2) { "PARTIAL CONNECTIVITY" } else { "CONNECTIVITY ISSUES DETECTED" }
Write-Host "   $overallStatus" -ForegroundColor $overallColor
Write-Host "   Passed: $passCount / $totalTests"
Write-Host "  =============================================`n" -ForegroundColor Cyan
