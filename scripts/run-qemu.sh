#!/bin/bash
# scripts/run-qemu.sh -- Launch QEMU with AgentOS image
# Run from WSL2: ./scripts/run-qemu.sh
set -e

BUILDROOT_DIR="${BUILDROOT_DIR:-$HOME/buildroot}"
BZIMAGE="$BUILDROOT_DIR/output/images/bzImage"
ROOTFS="$BUILDROOT_DIR/output/images/rootfs.ext2"

[ -f "$BZIMAGE" ] || { echo "ERROR: bzImage not found. Run ./scripts/build.sh first."; exit 1; }
[ -f "$ROOTFS" ] || { echo "ERROR: rootfs.ext2 not found. Run ./scripts/build.sh first."; exit 1; }

echo "==> Launching AgentOS in QEMU (2G RAM, 2 cores, KVM)"
echo "==> Exit with Ctrl+A then X"
echo ""

exec qemu-system-x86_64 \
    -M pc \
    -kernel "$BZIMAGE" \
    -drive "file=$ROOTFS,if=virtio,format=raw" \
    -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
    -nographic \
    -m 2G \
    -smp 2 \
    -enable-kvm \
    -net nic,model=virtio \
    -net user \
    "$@"
