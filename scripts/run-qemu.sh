#!/bin/bash
# Boot AgentOS in QEMU with KVM acceleration (run from WSL2)
# Usage: ./scripts/run-qemu.sh
set -e

BUILDROOT_DIR="${BUILDROOT_DIR:-$HOME/buildroot}"
IMAGES="${BUILDROOT_DIR}/output/images"

# Clean PATH to avoid Windows paths with spaces
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

exec qemu-system-x86_64 \
    -M pc \
    -enable-kvm \
    -kernel "${IMAGES}/bzImage" \
    -drive "file=${IMAGES}/rootfs.ext2,if=virtio,format=raw" \
    -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
    -nographic \
    -m 256 \
    -smp 2 \
    -net nic,model=virtio \
    -net user \
    "$@"
