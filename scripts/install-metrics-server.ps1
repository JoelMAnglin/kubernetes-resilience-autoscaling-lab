[CmdletBinding()]
param([string]$Version = "v0.9.0")
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Url = "https://github.com/kubernetes-sigs/metrics-server/releases/download/$Version/components.yaml"
kubectl apply -f $Url
kubectl patch deployment metrics-server -n kube-system --type strategic --patch-file (Join-Path $RepoRoot "k8s\metrics-server-kind-patch.yaml")
if ($LASTEXITCODE -ne 0) { throw "Metrics Server kind patch failed." }
kubectl rollout status deployment/metrics-server -n kube-system --timeout=180s
for ($i = 0; $i -lt 30; $i++) {
    kubectl top nodes *> $null
    if ($LASTEXITCODE -eq 0) { Write-Host "Metrics API is ready." -ForegroundColor Green; exit 0 }
    Start-Sleep -Seconds 3
}
throw "Metrics Server deployed, but the Metrics API did not become ready. See docs/troubleshooting.md."
