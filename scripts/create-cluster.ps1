[CmdletBinding()]
param([switch]$Recreate)
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Kind = Join-Path $RepoRoot "tools\kind.exe"
if (-not (Test-Path $Kind)) { & "$PSScriptRoot\install-kind.ps1" }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker Desktop is not ready." }
if ($Recreate) { & $Kind delete cluster --name resilience-lab }
$Existing = & $Kind get clusters
if ($Existing -notcontains "resilience-lab") {
    & $Kind create cluster --config (Join-Path $RepoRoot "kind\cluster.yaml") --wait 180s
    if ($LASTEXITCODE -ne 0) { throw "kind cluster creation failed." }
}
kubectl config use-context kind-resilience-lab
kubectl wait --for=condition=Ready nodes --all --timeout=180s
if ($LASTEXITCODE -ne 0) { throw "Not all kind nodes became ready." }
$Workers = @(kubectl get nodes -l node-role.kubernetes.io/control-plane!= -o name)
if ($Workers.Count -ne 3) { throw "Expected three worker nodes; found $($Workers.Count)." }
$Zones = @("zone-a", "zone-b", "zone-c")
for ($i = 0; $i -lt $Workers.Count; $i++) {
    kubectl label $Workers[$i] "topology.kubernetes.io/zone=$($Zones[$i])" --overwrite
}
kubectl get nodes -L topology.kubernetes.io/zone
