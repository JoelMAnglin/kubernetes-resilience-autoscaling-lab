# Architecture and Failure Model

```text
Browser / PowerShell load
          |
   resilience-gateway Service
          |
   Gateway Deployment (2–5 pods)
          |  retries + graceful degraded response
   resilient-backend Service
          |
   Backend Deployment (3–10 pods)
      zone-a | zone-b | zone-c

Metrics Server -> gateway HPA + backend HPA
Prometheus annotations -> optional monitoring stack
```

The gateway and backend are stateless. Kubernetes can replace any pod without data recovery. The
backend performs bounded CPU work so the autoscaler receives a repeatable utilization signal.

## Tolerance controls

| Failure or change | Control | Expected behavior |
|---|---|---|
| One pod exits | Deployment desired state + probes | Replacement pod becomes ready |
| One worker drains | Three zones + topology spread + PDB | Pods reschedule while minimum availability is preserved |
| Backend endpoint fails briefly | Gateway retry with bounded timeout | A later attempt succeeds or gateway returns a controlled degraded response |
| Demand rises | Two independent HPAs | Gateway reaches 5 and backend reaches 10 as CPU requires |
| Demand stops | Stabilized scale-down behavior | Replicas decrease gradually instead of flapping |
| Version changes | RollingUpdate | New pods become ready before unavailable capacity exceeds policy |
| Lateral traffic reaches backend | NetworkPolicy | Only gateway pods may connect to backend port 8080 |

PodDisruptionBudgets govern voluntary disruption such as node drain; they do not prevent involuntary
loss from a crashed node. Topology spread reduces correlated placement risk but cannot create more
physical failure domains than the cluster actually has.

