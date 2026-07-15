# Troubleshooting and Recovery Runbook

Use this sequence: confirm context, inspect desired state, inspect events, inspect pod details, inspect
logs, then change configuration. Avoid deleting resources before collecting evidence.

## Baseline evidence bundle

```powershell
kubectl config current-context
kubectl cluster-info
kubectl get nodes -L topology.kubernetes.io/zone
kubectl get deployment,pods,service,hpa,pdb -n resilience-lab -o wide
kubectl get events -n resilience-lab --sort-by=.lastTimestamp
kubectl top nodes
kubectl top pods -n resilience-lab
```

## kind download or execution fails

- Confirm Docker Desktop is running and Linux containers are selected.
- Confirm PowerShell can reach `github.com` without an intercepting proxy failure.
- Delete a partial `tools\kind.exe`, then rerun `scripts\install-kind.ps1`.
- Verify the pinned binary with `tools\kind.exe version`.

## Cluster creation stalls

```powershell
docker ps -a --filter name=resilience-lab
.\tools\kind.exe export logs .\evidence-output\kind-logs --name resilience-lab
.\tools\kind.exe delete cluster --name resilience-lab
.\scripts\create-cluster.ps1
```

Common causes are insufficient Docker memory, a stopped Docker engine, VPN/proxy interference, or a
stale cluster with the same name. Allocate enough Docker Desktop memory for four Kubernetes nodes.

## Wrong kubectl context

```powershell
kubectl config get-contexts
kubectl config use-context kind-resilience-lab
```

Never run cleanup or chaos scripts until `kubectl config current-context` returns
`kind-resilience-lab`.

## Metrics Server is unavailable

Symptoms: HPA shows `<unknown>/50%`, `kubectl top` fails, or `ScalingActive=False`.

```powershell
kubectl get deployment,pods -n kube-system -l k8s-app=metrics-server
kubectl logs -n kube-system deployment/metrics-server --tail=200
kubectl get apiservice v1beta1.metrics.k8s.io -o yaml
kubectl get --raw /apis/metrics.k8s.io/v1beta1/nodes
```

The kind cluster uses self-signed kubelet certificates, so the setup script adds
`--kubelet-insecure-tls` only to this local lab. Do not copy that exception into production.

## HPA does not scale

```powershell
kubectl describe hpa resilience-gateway -n resilience-lab
kubectl describe hpa resilient-backend -n resilience-lab
kubectl top pods -n resilience-lab
kubectl get hpa,pods -n resilience-lab -w
```

Confirm Metrics Server works, CPU requests exist, the load reaches `/api/request`, and backend work
iterations are high enough for the workstation. Increase workers or iterations gradually. Allow time
for metrics sampling and pod readiness.

## Pods remain Pending

```powershell
kubectl get nodes -L topology.kubernetes.io/zone
kubectl describe pod -n resilience-lab <pod-name>
kubectl get events -n resilience-lab --sort-by=.lastTimestamp
```

`DoNotSchedule` topology rules require labeled workers. Reapply labels with
`scripts\create-cluster.ps1`. A drained or cordoned worker can also make the three-zone backend
constraint unsatisfiable.

## `ImagePullBackOff` or `ErrImageNeverPull`

```powershell
docker images kubernetes-resilience-autoscaling-lab
.\tools\kind.exe load docker-image kubernetes-resilience-autoscaling-lab:local --name resilience-lab
kubectl rollout restart deployment -n resilience-lab
```

Build and load the exact `:local` tag. kind nodes do not automatically see images in the host Docker
image store.

## Readiness or liveness probes fail

```powershell
kubectl describe pod -n resilience-lab <pod-name>
kubectl logs -n resilience-lab <pod-name> --previous
kubectl logs -n resilience-lab <pod-name>
```

Check container startup, port 8080, read-only filesystem errors, memory pressure, and incorrect probe
paths. Startup probes should protect slow initialization; do not hide a persistent failure by merely
increasing thresholds.

## Gateway returns degraded responses

The gateway remains responsive after three failed backend attempts. Diagnose the backend path:

```powershell
kubectl get endpointslice -n resilience-lab -l kubernetes.io/service-name=resilient-backend
kubectl get pods -n resilience-lab -l app.kubernetes.io/name=resilient-backend
kubectl logs -n resilience-lab deployment/resilience-gateway --tail=200
kubectl logs -n resilience-lab deployment/resilient-backend --tail=200
kubectl get networkpolicy -n resilience-lab
```

Confirm the Service has ready endpoints and the NetworkPolicy still permits gateway-labeled pods.

## NetworkPolicy blocks intended traffic

```powershell
kubectl describe networkpolicy -n resilience-lab
kubectl get pod -n resilience-lab --show-labels
```

Policies match labels. If deployment labels change without updating policy selectors, backend access
will fail. Restore matching labels and reapply the base manifests.

## Node drain is blocked by a PDB

This can be correct behavior. Inspect:

```powershell
kubectl get pdb -n resilience-lab
kubectl describe pdb -n resilience-lab
kubectl get pods -n resilience-lab -o wide
```

Wait for replacement pods to become ready. Do not use `--disable-eviction` merely to force the demo;
that bypasses the protection being tested. If the topology constraint cannot schedule a replacement,
uncordon the worker and repair zone labels or capacity.

## Worker remains cordoned

```powershell
kubectl get nodes
kubectl uncordon <worker-name>
```

The drain script normally uncordons the worker, but interruption can leave scheduling disabled.

## Rolling update times out

```powershell
kubectl rollout status deployment/resilience-gateway -n resilience-lab
kubectl rollout history deployment/resilience-gateway -n resilience-lab
kubectl get replicaset -n resilience-lab
kubectl describe deployment resilience-gateway -n resilience-lab
kubectl rollout undo deployment/resilience-gateway -n resilience-lab
```

Collect events and logs before rollback. Typical causes are an unavailable image, failed probe,
unsatisfiable topology rule, or insufficient node resources.

## Port 18090 is already used

```powershell
.\scripts\port-forward.ps1 -LocalPort 18091
.\scripts\verify.ps1 -BaseUrl http://127.0.0.1:18091
```

Only one port-forward process can bind a given local port.

## Full reset

```powershell
.\scripts\cleanup.ps1 -DeleteCluster
.\scripts\create-cluster.ps1
.\scripts\install-metrics-server.ps1
.\scripts\deploy.ps1
```

Use a full reset after collecting evidence when the cluster state is no longer trustworthy.

