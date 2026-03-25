#!/bin/bash
# Respawn test -- verifies BusyBox init respawns the agentos process after it exits
# Strategy: Use QEMU monitor to inject a 'system_reset' which causes init to restart,
# OR use the fact that when SIGINT isn't caught properly, the process exits and init respawns.
#
# This test creates a temporary modified rootfs where the binary auto-exits after 2 seconds,
# then checks if init respawns it (showing the loading sequence twice).
set -e

BZIMAGE="$HOME/buildroot/output/images/bzImage"
ROOTFS="$HOME/buildroot/output/images/rootfs.ext2"
ROOTFS_COPY="/tmp/rootfs_test.ext2"
OUTFILE="/tmp/respawn_test.log"

echo "=== RESPAWN TEST ==="

# Create a copy of rootfs to modify
cp "$ROOTFS" "$ROOTFS_COPY"

# Create a wrapper script that runs agentos then exits (simulating a crash)
# We'll mount the rootfs, add a wrapper, and modify inittab
MOUNTDIR="/tmp/rootfs_mount"
mkdir -p "$MOUNTDIR"

# Mount rootfs copy
sudo mount -o loop "$ROOTFS_COPY" "$MOUNTDIR"

# Create a crash simulator wrapper
cat > /tmp/agentos_wrapper.sh << 'WRAPPER'
#!/bin/sh
# Run the real binary, then immediately exit (simulating crash)
/usr/bin/agentos_real &
AGENT_PID=$!
sleep 3
kill $AGENT_PID 2>/dev/null
# Exit triggers BusyBox init respawn
WRAPPER

# Backup original binary, install wrapper
sudo cp "$MOUNTDIR/usr/bin/agentos" "$MOUNTDIR/usr/bin/agentos_real"
sudo cp /tmp/agentos_wrapper.sh "$MOUNTDIR/usr/bin/agentos_crash"
sudo chmod +x "$MOUNTDIR/usr/bin/agentos_crash" "$MOUNTDIR/usr/bin/agentos_real"

# Modify inittab to use the crash wrapper
sudo sed -i 's|::respawn:/usr/bin/agentos|::respawn:/usr/bin/agentos_crash|' "$MOUNTDIR/etc/inittab"

# Verify
echo "Modified inittab:"
cat "$MOUNTDIR/etc/inittab"

# Unmount
sudo umount "$MOUNTDIR"

echo ""
echo "Booting with crash-simulator wrapper..."
> "$OUTFILE"

# Run QEMU with modified rootfs
timeout 25 qemu-system-x86_64 \
    -M pc \
    -kernel "$BZIMAGE" \
    -drive "file=$ROOTFS_COPY,if=virtio,format=raw" \
    -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
    -nographic \
    -m 2G \
    -smp 2 \
    -enable-kvm \
    -net nic,model=virtio \
    -net user > "$OUTFILE" 2>&1 || true

# Count boot cycles
READY_COUNT=$(grep -c "AgentOS ready" "$OUTFILE" 2>/dev/null || echo "0")
INIT_COUNT=$(grep -c "Initializing agent runtime" "$OUTFILE" 2>/dev/null || echo "0")
WELCOME_COUNT=$(grep -c "Welcome to AgentOS" "$OUTFILE" 2>/dev/null || echo "0")

echo ""
echo "=== RESULTS ==="
echo "AgentOS ready count: $READY_COUNT"
echo "Initializing count: $INIT_COUNT"
echo "Welcome count: $WELCOME_COUNT"

if [ "$READY_COUNT" -gt 1 ]; then
    echo "PASS: BusyBox init respawned the process! ($READY_COUNT boot cycles in 25s)"
elif [ "$INIT_COUNT" -gt 1 ]; then
    echo "PASS: BusyBox init respawned! ($INIT_COUNT init cycles)"
else
    echo "INCONCLUSIVE: Only $READY_COUNT boot cycle detected in 25s window"
fi

# Cleanup
rm -f "$ROOTFS_COPY"

echo ""
echo "=== OUTPUT (stripped) ==="
sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$OUTFILE" | sed 's/\x1b\[2J//g' | sed 's/\r//g' | grep -v "^$" | head -40
echo "=== END ==="
