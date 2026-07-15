[CmdletBinding()]
param([switch]$SkipBuild)
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Kind = Join-Path $RepoRoot "tools\kind.exe"
Push-Location $RepoRoot
try {
    kubectl config use-context kind-resilience-lab
    if (-not $SkipBuild) {
        docker build -t kubernetes-resilience-autoscaling-lab:local .
        if ($LASTEXITCODE -ne 0) { throw "Image build failed." }
    }
    & $Kind load docker-image kubernetes-resilience-autoscaling-lab:local --name resilience-lab
    kubectl apply --server-side -f k8s/base/namespace.yaml
    kubectl apply -k k8s/base
    kubectl rollout status deployment/resilient-backend -n resilience-lab --timeout=180s
    kubectl rollout status deployment/resilience-gateway -n resilience-lab --timeout=180s
    kubectl get pods -n resilience-lab -o wide
    kubectl get hpa,pdb -n resilience-lab
} finally { Pop-Location }

