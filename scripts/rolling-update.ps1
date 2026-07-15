[CmdletBinding()]
param()
$ErrorActionPreference = "Stop"
$Stamp = Get-Date -Format 'yyyyMMddHHmmss'
kubectl set env deployment/resilience-gateway -n resilience-lab "DEMO_ROLLOUT=$Stamp"
kubectl set env deployment/resilient-backend -n resilience-lab "DEMO_ROLLOUT=$Stamp"
kubectl rollout status deployment/resilience-gateway -n resilience-lab --timeout=180s
kubectl rollout status deployment/resilient-backend -n resilience-lab --timeout=180s
kubectl rollout history deployment/resilience-gateway -n resilience-lab
kubectl rollout history deployment/resilient-backend -n resilience-lab

