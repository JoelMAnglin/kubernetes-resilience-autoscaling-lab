# Kubernetes Resilience and Autoscaling Lab

An advanced, repeatable Kubernetes portfolio lab that runs a fault-tolerant gateway and CPU-bound
backend across three worker nodes, scales both tiers independently, and verifies behavior during
load, pod loss, node drain, and rolling updates.

## Portfolio outcomes

- Multi-node local Kubernetes with one control plane and three workers
- Zone labels, topology spread constraints, and pod anti-affinity
- Gateway HPA from 2–5 pods and backend HPA from 3–10 pods
- PodDisruptionBudgets that protect voluntary maintenance
- Startup, readiness, and liveness probes
- Retry and controlled degraded responses when backends are unavailable
- Non-root, read-only containers with dropped capabilities and no service-account token
- NetworkPolicy that restricts backend ingress to gateway pods
- Prometheus-compatible application metrics
- Automated load, pod-chaos, node-drain, rollout, verification, and cleanup scripts
- CI validation for application, container, Compose, PowerShell, and Kubernetes resources

## Architecture

```text
Browser / load generator
        |
Gateway Service -> Gateway pods (2–5)
        |             retry + fallback
Backend Service -> Backend pods (3–10)
                    zone-a | zone-b | zone-c

Metrics Server -> two HPAs
PDB + topology spread -> maintenance tolerance
```

See [architecture and failure model](docs/architecture.md).

## Verified evidence

These screenshots were captured from the live three-worker kind deployment on 2026-07-15. The
30-request burst drove the backend HPA from three to six replicas, and traffic continued after a
backend pod was deleted and replaced.

![Healthy multi-node dashboard](docs/evidence/01-dashboard-healthy.png)

![Traffic distributed across backend pods](docs/evidence/02-dashboard-traffic-distribution.png)

![Dashboard responsive after pod replacement](docs/evidence/03-dashboard-after-pod-recovery.png)

See the [evidence notes](docs/evidence/README.md) for the associated commands and observed results.

## Prerequisites

- Windows 11 and PowerShell 5.1 or 7
- Docker Desktop using Linux containers with at least 6 GB available memory
- `docker`, `kubectl`, `python`, and `git` in `PATH`
- Internet access for the pinned kind and Metrics Server releases

The scripts download kind `v0.32.0` into the ignored `tools` folder and install Metrics Server
`v0.9.0` from the official Kubernetes SIG release. No global kind installation is required.

## Repeatable quick start

Run every command from the repository root.

### 1. Install kind and create the cluster

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\install-kind.ps1"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\create-cluster.ps1"
```

Expected: four ready nodes—one control plane plus workers labeled `zone-a`, `zone-b`, and `zone-c`.

### 2. Install the local metrics pipeline

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\install-metrics-server.ps1"
kubectl top nodes
```

The script adds `--kubelet-insecure-tls` because kind uses self-signed kubelet certificates. That
exception is local-lab-specific and must not be copied into production.

### 3. Build, load, and deploy

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\deploy.ps1"
```

The script builds the image, loads it into every kind node, applies the Kubernetes base, waits for
both Deployments, and prints pods, HPAs, and PDBs.

### 4. Open the dashboard

Keep this running in a second PowerShell window:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\port-forward.ps1"
```

- Dashboard: http://127.0.0.1:18090/
- Swagger: http://127.0.0.1:18090/docs
- Gateway metrics: http://127.0.0.1:18090/metrics

### 5. Verify the healthy baseline

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\verify.ps1"
kubectl get nodes -L topology.kubernetes.io/zone
kubectl get pods -n resilience-lab -o wide
kubectl get hpa,pdb -n resilience-lab
```

Expected: two gateway pods, three backend pods on separate workers, and live CPU values in both HPAs.

## Demonstrate independent autoscaling

Watch the cluster:

```powershell
kubectl get hpa,pods -n resilience-lab -w
```

Run load in another window while port-forwarding remains active:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\load-test.ps1" `
  -Workers 18 -DurationSeconds 120 -Iterations 450000
```

The gateway targets 55% CPU with a five-pod ceiling. The backend targets 50% CPU with a ten-pod
ceiling. Results vary with workstation capacity. Record observed replicas and HPA conditions rather
than assuming both tiers must reach their maximum.

## Demonstrate pod recovery

Keep the dashboard responsive, then run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\pod-chaos.ps1"
```

One backend pod is deleted. The Deployment restores the desired count while the Service routes to
remaining ready endpoints.

## Demonstrate maintenance tolerance

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\drain-worker.ps1"
```

The script drains one worker through the eviction API, uncordons it, and waits for application pods
and the Metrics API to recover. PDBs preserve at least one gateway and two backends during voluntary
disruption.

## Demonstrate a rolling update

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\rolling-update.ps1"
```

The script changes a harmless environment value, waits for both rollouts, and prints rollout history.
The port-forward helper automatically reconnects if its selected gateway pod is replaced.

## Demonstrate controlled degradation

Scale the backend temporarily to zero only in this isolated lab:

```powershell
kubectl scale deployment resilient-backend -n resilience-lab --replicas=0
```

Press **Run 30-request burst** in the dashboard. The gateway should remain healthy and return
`degraded` responses after bounded retries. Restore the backend immediately:

```powershell
kubectl scale deployment resilient-backend -n resilience-lab --replicas=3
kubectl rollout status deployment/resilient-backend -n resilience-lab --timeout=180s
```

The HPA may restore its configured minimum independently after its next reconciliation.

## Troubleshooting

The [troubleshooting runbook](docs/troubleshooting.md) covers:

- kind download and cluster creation
- wrong kubectl context
- Metrics Server and unknown HPA values
- insufficient load or missing CPU requests
- unschedulable topology constraints
- image loading and `ImagePullBackOff`
- probe failures and previous-container logs
- gateway fallback and missing Service endpoints
- NetworkPolicy label mismatches
- PDB-blocked drains and cordoned workers
- rollout timeouts and rollback
- port conflicts and full cluster reset

Actual problems encountered during construction are recorded in the
[troubleshooting journal](docs/troubleshooting-journal.md).

## Local development and validation

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -e ".[dev]"
python -m pytest
python -m ruff check .
python -m ruff format --check .
docker compose config --quiet
kubectl kustomize .\k8s\base
```

## Cleanup

Stop port-forwarding with `Ctrl+C`, then remove only the application:

```powershell
.\scripts\cleanup.ps1
```

Delete the complete disposable cluster:

```powershell
.\scripts\cleanup.ps1 -DeleteCluster
```

## Resume bullet

> Built a multi-node Kubernetes resilience lab with independently autoscaled gateway and backend
> tiers, topology-aware scheduling, PodDisruptionBudgets, health probes, retry/fallback behavior,
> NetworkPolicy controls, load testing, pod and node failure exercises, and automated CI validation.
