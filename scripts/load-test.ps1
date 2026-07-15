[CmdletBinding()]
param([string]$BaseUrl="http://127.0.0.1:18090",[int]$Workers=18,[int]$DurationSeconds=120,[int]$Iterations=450000)
$ErrorActionPreference = "Stop"
$Until = (Get-Date).AddSeconds($DurationSeconds)
$Jobs = 1..$Workers | ForEach-Object { Start-Job -ScriptBlock {
    param($Url,$Deadline,$Rounds) $Ok=0;$Degraded=0;$Failed=0
    while ((Get-Date) -lt $Deadline) { try { $r = Invoke-RestMethod "$Url/api/request?iterations=$Rounds" -TimeoutSec 30; if ($r.outcome -eq "success") { $Ok++ } else { $Degraded++ } } catch { $Failed++ } }
    [pscustomobject]@{Success=$Ok;Degraded=$Degraded;Failed=$Failed}
} -ArgumentList $BaseUrl,$Until,$Iterations }
Write-Host "Load running. Observe with: kubectl get hpa,pods -n resilience-lab -w" -ForegroundColor Cyan
$Results=$Jobs|Wait-Job|Receive-Job;$Jobs|Remove-Job -Force
$Results|Measure-Object Success,Degraded,Failed -Sum|Select-Object Property,Sum|Format-Table
