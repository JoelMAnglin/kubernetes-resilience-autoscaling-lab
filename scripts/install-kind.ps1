[CmdletBinding()]
param([string]$Version = "v0.32.0")
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$Tools = Join-Path $RepoRoot "tools"
$Kind = Join-Path $Tools "kind.exe"
New-Item -ItemType Directory -Force -Path $Tools | Out-Null
if (-not (Test-Path $Kind)) {
    $Url = "https://github.com/kubernetes-sigs/kind/releases/download/$Version/kind-windows-amd64"
    Write-Host "Downloading kind $Version from the official Kubernetes SIG repository..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $Url -OutFile $Kind -UseBasicParsing
}
& $Kind version
if ($LASTEXITCODE -ne 0) { throw "kind did not execute successfully." }
Write-Host "kind is available at $Kind" -ForegroundColor Green

