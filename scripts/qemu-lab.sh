#!/usr/bin/env bash
set -euo pipefail
work=$(mktemp -d)
trap 'sudo rm -rf "$work"' EXIT
kernel="/boot/vmlinuz-$(uname -r)"
sudo test -r "$kernel"
root="$work/root"
mkdir -p "$root"/{bin,proc,sys,dev}
cp /bin/busybox "$root/bin/busybox"
sudo mknod "$root/dev/console" c 5 1
cat > "$root/init" <<'EOF'
#!/bin/busybox sh
/bin/busybox mount -t proc proc /proc
/bin/busybox mount -t sysfs sysfs /sys
echo "GUEST_BOOT_OK"
/bin/busybox grep MemTotal /proc/meminfo
/bin/busybox uname -r
echo "GUEST_SHUTDOWN_OK"
/bin/busybox poweroff -f
EOF
chmod +x "$root/init"
(cd "$root"; sudo find . -print0 | sudo cpio --null -o -H newc 2>/dev/null | gzip > "$work/initrd.gz")
accel=tcg
if sudo test -c /dev/kvm && sudo test -w /dev/kvm; then accel=kvm; fi
echo "QEMU accelerator: $accel"
sudo timeout 180 qemu-system-x86_64 -accel "$accel" -m 512 -smp 1 -kernel "$kernel" -initrd "$work/initrd.gz" -append "console=ttyS0 rdinit=/init panic=-1" -display none -serial stdio -monitor none -no-reboot > "$work/guest.log" 2>&1
cat "$work/guest.log"
grep -q GUEST_BOOT_OK "$work/guest.log"
grep -q GUEST_SHUTDOWN_OK "$work/guest.log"
grep -q MemTotal "$work/guest.log"
