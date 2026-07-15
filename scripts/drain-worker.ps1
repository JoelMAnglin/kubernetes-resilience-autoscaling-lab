[CmdletBinding()]
param()
$ErrorActionPreference = "Stop"
$Node = kubectl get nodes -l node-role.kubernetes.io/control-plane!= -o jsonpath='{.items[0].metadata.name}'
if (-not $Node) { throw "No worker node found." }
Write-Host "Draining $Node. PodDisruptionBudgets may serialize voluntary evictions." -ForegroundColor Yellow
kubectl drain $Node --ignore-daemonsets --delete-emptydir-data --timeout=180s
kubectl get pods -n resilience-lab -o wide
kubectl uncordon $Node
kubectl wait --for=condition=Ready pods --all -n resilience-lab --timeout=180s
kubectl wait --for=condition=Available deployment/metrics-server -n kube-system --timeout=180s
kubectl wait --for=condition=Available apiservice/v1beta1.metrics.k8s.io --timeout=180s
kubectl top nodes
Write-Host "$Node returned to service; application pods and the Metrics API recovered." -ForegroundColor Green
