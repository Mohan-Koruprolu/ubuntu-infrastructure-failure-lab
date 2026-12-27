#!/usr/bin/env bash
set -euo pipefail
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_ENVIRONMENT:-}" == github-hosted ]]
name="linuxrx-lab-$$"
cleanup() { sudo lxc delete "$name" --force >/dev/null 2>&1 || true; }
trap cleanup EXIT
if ! snap list lxd >/dev/null 2>&1; then
  sudo snap install lxd --channel=5.21/stable
fi
sudo lxd waitready --timeout=60
sudo lxd init --auto
sudo lxc launch ubuntu:24.04 "$name" -c limits.memory=512MiB
sudo lxc exec "$name" -- sh -c 'cat /etc/os-release; cat /proc/1/status | head -n 5; cat /sys/fs/cgroup/memory.max'
test "$(sudo lxc config get "$name" limits.memory)" = 512MiB
sudo lxc config set "$name" limits.memory=768MiB
test "$(sudo lxc config get "$name" limits.memory)" = 768MiB
sudo lxc exec "$name" -- sh -c 'cat /sys/fs/cgroup/memory.max; test "$(cat /sys/fs/cgroup/memory.max)" = 805306368'
sudo lxc stop "$name"
test "$(sudo lxc list "$name" -f json | python3 -c 'import sys,json; print(json.load(sys.stdin)[0]["status"])')" = Stopped
sudo lxc start "$name"
sudo lxc exec "$name" -- true
echo "LXD container lifecycle and cgroup memory limit verified"
