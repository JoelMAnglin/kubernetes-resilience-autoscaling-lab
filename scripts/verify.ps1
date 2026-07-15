[CmdletBinding()]
param([string]$BaseUrl = "http://127.0.0.1:18090")
$ErrorActionPreference = "Stop"
foreach ($Path in @("/healthz", "/readyz")) {
    $Result = Invoke-RestMethod "$BaseUrl$Path" -TimeoutSec 10
    if ($Result.status -notin @("healthy", "ready")) { throw "$Path failed." }
    Write-Host "[PASS] $Path -> $($Result.status)" -ForegroundColor Green
}
$Work = Invoke-RestMethod "$BaseUrl/api/request?iterations=1000" -TimeoutSec 20
if ($Work.outcome -ne "success") { throw "Backend work request did not succeed." }
Write-Host "[PASS] gateway $($Work.gateway_pod) reached backend $($Work.backend_pod) on $($Work.node)" -ForegroundColor Green
$Pods = kubectl get pods -n resilience-lab -o json | ConvertFrom-Json
$NotReady = @($Pods.items | Where-Object { -not $_.status.containerStatuses[0].ready })
if ($NotReady.Count) { throw "$($NotReady.Count) pods are not ready." }
Write-Host "[PASS] all $($Pods.items.Count) pods are ready" -ForegroundColor Green
kubectl get hpa,pdb -n resilience-lab

