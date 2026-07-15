[CmdletBinding()]
param()
$ErrorActionPreference = "Stop"
$Pod = kubectl get pods -n resilience-lab -l app.kubernetes.io/name=resilient-backend -o jsonpath='{.items[0].metadata.name}'
if (-not $Pod) { throw "No backend pod found." }
kubectl delete pod $Pod -n resilience-lab
kubectl rollout status deployment/resilient-backend -n resilience-lab --timeout=180s
kubectl get pods -n resilience-lab -o wide
Write-Host "Deleted $Pod; the Deployment restored its desired state." -ForegroundColor Green

