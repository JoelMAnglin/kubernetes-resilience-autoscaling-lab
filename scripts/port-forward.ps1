[CmdletBinding()]
param([int]$LocalPort = 18090)
$ErrorActionPreference = "Stop"
Write-Host "Dashboard: http://127.0.0.1:$LocalPort/" -ForegroundColor Cyan
Write-Host "Swagger:   http://127.0.0.1:$LocalPort/docs" -ForegroundColor Cyan
while ($true) {
    kubectl port-forward -n resilience-lab service/resilience-gateway "${LocalPort}:80"
    Write-Warning "Port-forward ended (often because its selected gateway pod rolled). Reconnecting in 2 seconds; press Ctrl+C to stop."
    Start-Sleep -Seconds 2
}
