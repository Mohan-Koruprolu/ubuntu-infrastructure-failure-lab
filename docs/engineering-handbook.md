# Ubuntu Infrastructure Failure Lab | Engineering handbook

[Repository](../README.md) · [Kubernetes experiment](kubernetes-experiment.md) · [CI](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions)

**Purpose:** reproduce network and virtualization symptoms, isolate the failing layer, and verify recovery. AI-assisted lab. The local TCP test, disposable kind experiment, QEMU guest and LXD lifecycle tests are separate environments, not one integrated enterprise cluster.

## 1. Beginner to expert learning path

| Level | Competency |
|---|---|
| Beginner | IP, DNS, TCP, process, VM, container, Pod, Service |
| Intermediate | Distinguish name resolution vs connection failure; trace Service endpoints |
| Advanced | Debug reconciliation and JSON handling; explain guest boot and cgroups |
| Expert | Distinguish network/control-plane layers; defend experiment validity, permissions and isolation |

### Foundations

DNS translates a name into addresses; TCP attempts a connection to an address and port. Connection refused usually means an active rejection or no listening socket, while timeout can involve packet filtering, loss or an unreachable path. A successful TCP handshake proves only transport connectivity, not application correctness.

A VM runs a guest kernel on virtual hardware. QEMU emulates hardware; KVM provides hardware-assisted virtualization when available. A system container shares the host kernel but isolates processes, mounts and networking using namespaces, and controls resources with cgroups. LXD manages system containers and VMs. Kubernetes orchestrates workloads: Pods have network identities; a Service provides a stable abstraction for selected Pods; EndpointSlices track backend addresses and readiness. CoreDNS provides service discovery; the data-plane implementation routes Service traffic.

## 2. System context and component map

```mermaid
flowchart TB
    O["Operator or GitHub Actions"] --> L["local_lab.py"]
    L --> P["probe.py: DNS and TCP"]
    P --> T["Loopback listener"]
    O --> K["scripts/kind-lab.sh"]
    K --> API["Dedicated kubeconfig + kind API"]
    API --> DEP["Deployment: web"]
    API --> SVC["Service: web"]
    DEP --> POD["nginx Pod"]
    SVC --> EP["EndpointSlice controller"]
    POD --> EP
    EP --> E["endpoints.py: ready count"]
    E --> K
    O --> Q["QEMU guest boot lab"]
    O --> X["LXD lifecycle lab"]
    Q --> G["Guest kernel + initramfs"]
    X --> C["Shared-kernel Ubuntu container"]
```

| File | Purpose |
|---|---|
| probe.py | Resolve host with getaddrinfo; attempt socket connection and report stage |
| local_lab.py | Bind a loopback port, observe healthy, close, restart, verify |
| endpoints.py | Count explicit ready endpoints; normalize null endpoints |
| k8s/lab.yaml | Namespace, nginx Deployment, Service |
| scripts/kind-lab.sh | Create isolated cluster, change selector, observe recovery, clean up |
| scripts/qemu-lab.sh | Build minimal initramfs; boot host kernel as guest; verify markers |
| scripts/lxd-lab.sh | Launch isolated container, check memory limits, stop/start |
| .github/workflows | Python tests, Kubernetes lab, separate virtualization jobs |

## 3. Local transport experiment

```mermaid
sequenceDiagram
    participant L as Lab
    participant P as Probe
    participant S as Socket listener
    L->>S: Bind ephemeral loopback port and listen
    L->>P: Probe host and port
    P->>S: TCP connect
    P-->>L: Baseline OK
    L->>S: Close listener
    L->>P: Probe same port
    P-->>L: TCP failure
    L->>S: Bind and listen again
    L->>P: Probe again
    P-->>L: Recovery OK
```

```bash
python3 local_lab.py
python3 -m unittest discover -v
python3 probe.py localhost 8080
```

Report fields: stage (dns/tcp), ok, addresses and elapsed_ms on success, error on failure. local_lab includes baseline, outage, recovery and verified. The timeout applies to socket operations; getaddrinfo is not independently bounded by the configured connection timeout. Report time includes resolution; socket.create_connection may resolve again. An ephemeral port limits conflicts but does not eliminate the race between close and rebind. No root privilege required.

## 4. Kubernetes incident: control plane versus data plane

```mermaid
flowchart LR
    CL["In-cluster client"] --> DNS["CoreDNS: web Service name"]
    DNS --> VIP["Service cluster IP"]
    VIP --> DP["Service data plane"]
    DP --> POD["Ready nginx backend"]
    SEL["Service selector app=web"] --> CTRL["EndpointSlice reconciliation"]
    LABEL["Pod label app=web"] --> CTRL
    CTRL --> ES["Ready endpoint list"]
    ES -. "Programs backend set" .-> DP
```

This is the conceptual request path. The automated selector lab asserts EndpointSlice readiness counts, not a full HTTP transaction through that path. The manual experiment describes adding HTTP verification.

```mermaid
stateDiagram-v2
    [*] --> Healthy
    Healthy --> WaitingForRemoval: Selector changed
    WaitingForRemoval --> Outage: Ready endpoints = 0
    Outage --> WaitingForRestore: Selector restored
    WaitingForRestore --> Healthy: Ready endpoints = 1
    Healthy --> [*]: Delete temporary cluster
```

### Run the lab

Requirements: Docker, kind, kubectl, Python 3 and Bash; sufficient VM resources and image registry access. From repository root run bash scripts/kind-lab.sh. It creates a named disposable cluster and kubeconfig, applies resources, waits for rollout, patches the selector to an unmatched label, polls ready_count until zero, restores the label, waits for one, and cleans up using an EXIT trap. Never run ad hoc patches against a shared context.

### Real defect encountered during CI

| Observation | Analysis |
|---|---|
| Original CI failed during outage | Python TypeError: NoneType is not iterable |
| Root cause | dict.get("endpoints", []) returns None when key exists with null |
| Corrective action | endpoints.py uses item.get("endpoints") or []; validates items is a list |
| Additional guard | shell waits for successful parsing before treating a result as zero |
| Regression | null endpoints, mixed readiness, missing items field |
| Verification | [Failed run](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52084881024) → [Passed cluster rerun](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52087280307) |

Why important: a parser exception is not proof of network outage. Separate the measurement system failing from the workload failing. Ready count uses explicit true, a conservative choice for this lab. EndpointSlice semantics may treat omitted ready as unknown/ready for some consumers; do not substitute this parser for a general Kubernetes service controller.

## 5. Virtualization: QEMU and LXD

```mermaid
flowchart TB
    subgraph Host["Linux host / disposable CI runner"]
      H["Host kernel"]
      KVM["/dev/kvm accelerator"]
      Q["QEMU process"]
      L["LXD daemon"]
      Q --> KVM --> H
      L --> N["Namespaces + cgroups"]
      N --> H
      Q --> VM["Guest kernel + BusyBox initramfs"]
      N --> CT["Ubuntu container userspace"]
    end
```

QEMU builds a temporary initramfs containing static BusyBox, init and console device. It starts a 512 MiB, one-vCPU guest with serial output, procfs/sysfs mounts, boot/shutdown markers and a timeout. The workflow selects KVM if available, otherwise TCG. The [virtualization run](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52088052753) passed; its logs report KVM acceleration and both guest markers. This is a boot test, not performance benchmarking, live migration or a full Ubuntu VM installation.

LXD lab runs only on a disposable hosted runner. It initializes LXD, launches ubuntu:24.04 with 512 MiB limit, increases it to 768 MiB, verifies cgroup memory.max = 805306368 bytes, stops/starts the container and cleans up. A memory limit is not a memory reservation or proof of OOM behavior. This test passed in the same linked virtualization run. Do not run LXD initialization on a machine with an existing configuration.

```mermaid
sequenceDiagram
    participant R as CI runner
    participant L as LXD
    participant C as Container
    R->>L: Launch with 512 MiB limit
    L->>C: Apply cgroup configuration
    R->>L: Set 768 MiB limit
    R->>C: Read memory.max
    C-->>R: 805306368
    R->>L: Stop, assert Stopped
    R->>L: Start, execute true
    R->>L: Delete test container
```

## 6. Advanced troubleshooting runbook

Start with scope: is one Pod, one node, one namespace, one client or the whole cluster affected? Capture current context, versions and timestamps before changing state.

| Symptom | Read-only evidence | Likely direction |
|---|---|---|
| Name fails | getent hosts, resolver config, CoreDNS logs | DNS |
| Name works, TCP fails | ss -lnt, probe, ip route, firewall evidence | Listener, routing or filtering |
| Pod Ready, Service has no endpoints | kubectl get svc, pods --show-labels, endpointslices | Selector/readiness/reconciliation |
| Endpoint exists, HTTP fails | Authorized client request, app logs, CNI policy | Transport/data plane/app |
| VM fails to boot | Serial output, kernel/initrd compatibility, /dev/kvm | Guest boot/accelerator |
| Container memory cap | lxc config, cgroup memory.max, memory.events | Resource isolation |
| Script returns unexpected zero | Exit code, stderr, raw JSON | Diagnostic tool itself |

A timeout is a deadline, not a root cause. Polling accommodates controller reconciliation. Collect before/during/after evidence and verify both restoration and observed scope. Preserve the first failure logs rather than deleting them.

## 7. Expert questions and boundaries

- **Service vs EndpointSlice?** Service declares a stable access mechanism; EndpointSlices describe backends, and controller/data-plane reconciliation is asynchronous.
- **Why not simply restart everything?** It destroys causal evidence, can widen impact, and masks the root defect. Reproduce and isolate before changing state.
- **KVM vs QEMU?** QEMU supplies virtual device model and machine orchestration; KVM accelerates guest CPU execution via kernel virtualization. TCG is software emulation.
- **Container vs VM?** Namespace/cgroup isolation with shared kernel vs distinct guest kernel. Neither implies immunity to host resource pressure.
- **What could fail in the tests?** Image pulls, virtualization availability, cgroup version, API schema changes, local port races, slow controllers or cleanup errors.
- **What would you add next?** Actual in-cluster HTTP baseline/outage/recovery, DNS failure, MTU/CNI investigation, OVS flow inspection and a multi-node lab. None of these are claimed as implemented.

### Demo

Run the local outage experiment, draw the Service selector path, show the null field failure and exact patch, then compare KVM serial output with LXD cgroup evidence. Explain why each experiment supports a narrower claim than a production environment.

### References

- [Kubernetes Services](https://kubernetes.io/docs/concepts/services-networking/service/)
- [EndpointSlices](https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/)
- [kind](https://kind.sigs.k8s.io/)
- [QEMU](https://www.qemu.org/docs/master/)
- [LXD](https://documentation.ubuntu.com/lxd/)
- [Linux cgroup v2](https://docs.kernel.org/admin-guide/cgroup-v2.html)
