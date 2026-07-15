[CmdletBinding()]
param([switch]$DeleteCluster)
$RepoRoot = Split-Path -Parent $PSScriptRoot
if ($DeleteCluster) { & (Join-Path $RepoRoot 'tools\kind.exe') delete cluster --name resilience-lab }
else { kubectl delete namespace resilience-lab --ignore-not-found=true }

