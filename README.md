# Ubuntu Infrastructure Failure Lab

**[Engineering handbook: beginner to expert, architecture diagrams, runbooks and interview guide](docs/engineering-handbook.md)**

Reproduce connectivity faults, isolate the failing layer and verify recovery. AI-assisted lab; no production infrastructure is modified.

```sh
python3 local_lab.py
python3 probe.py localhost 8080
python3 -m unittest discover -v
```

The local lab exercises TCP listener availability; DNS resolution and transport failures are reported separately.

## Kubernetes Service selector failure

With kind, Docker and kubectl available, run `bash scripts/kind-lab.sh`. The script uses a dedicated temporary cluster and kubeconfig, deploys a workload, changes the Service selector, checks ready endpoints disappearing, restores the selector and verifies recovery.

### Actual engineering incident: null EndpointSlice

- [Original failed run](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52084881024): Python raised TypeError when the API returned null for endpoints during the outage.
- Root cause: a default value passed to dict.get only applies when the key is absent, not when it explicitly contains null.
- Fix: [endpoint parser](endpoints.py) handles empty/null arrays and rejects a response missing the items field. The shell waits for a successful parse rather than interpreting a command failure as zero endpoints.
- [Regression tests](test_endpoints.py) cover null, ready/unready endpoints and malformed responses.
- [Successful rerun](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52087280307) verifies the actual cluster experiment after the correction.

This establishes Service endpoint recovery, not every possible network failure. The [virtualization workflow](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/workflows/virtualization.yml) also exercises QEMU guest boot (KVM when available, TCG otherwise) and LXD container lifecycle and memory limits. [Virtualization CI passed](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions/runs/52088052753); the logs confirm KVM acceleration, guest boot/shutdown and LXD cgroup memory limit/lifecycle verification. OVS and additional cross-layer incidents remain future scenarios.

[CI](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions)
