# Ubuntu Infrastructure Failure Lab

AI-assisted troubleshooting portfolio focused on reproducible connectivity failures and recovery.

```sh
python3 probe.py localhost 8080
python3 local_lab.py
python3 -m unittest discover -v
```

The local experiment verifies TCP listener availability, outage, and recovery. DNS resolution is reported separately from TCP connection failures.

## Kubernetes experiment

With Docker, kind and kubectl installed, run `bash scripts/kind-lab.sh` from the repository root. The script creates a temporary cluster and a dedicated namespace, changes a Service selector, observes ready endpoints disappearing, restores the selector and verifies recovery. Use only a disposable Docker environment.

[CI and lab results](https://github.com/Mohan-Koruprolu/ubuntu-infrastructure-failure-lab/actions). The Kubernetes workflow has been configured; check its actual run conclusion before claiming successful execution. KVM, LXD, OVS and additional cross-layer incidents remain pending.
