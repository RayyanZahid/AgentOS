#!/bin/bash
# Automated boot test -- captures QEMU output and measures boot time
set -e

BZIMAGE="$HOME/buildroot/output/images/bzImage"
ROOTFS="$HOME/buildroot/output/images/rootfs.ext2"
OUTFILE="/tmp/qemu_boot_test.log"

echo "Starting QEMU boot test..."
START_TIME=$(date +%s%N)
echo "START_NANOS=$START_TIME" > "$OUTFILE"

# Run QEMU with timeout, capture to file
timeout 45 qemu-system-x86_64 \
    -M pc \
    -kernel "$BZIMAGE" \
    -drive "file=$ROOTFS,if=virtio,format=raw" \
    -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
    -nographic \
    -m 2G \
    -smp 2 \
    -enable-kvm \
    -net nic,model=virtio \
    -net user >> "$OUTFILE" 2>&1 &

QEMU_PID=$!

# Poll for "AgentOS ready" in the output
BOOT_MS=0
for i in $(seq 1 90); do
    sleep 0.5
    if grep -q "AgentOS ready" "$OUTFILE" 2>/dev/null; then
        END_TIME=$(date +%s%N)
        BOOT_MS=$(( (END_TIME - START_TIME) / 1000000 ))
        echo "BOOT_COMPLETE_MS=$BOOT_MS" >> "$OUTFILE"
        echo "Boot complete in ${BOOT_MS}ms"
        sleep 2
        kill "$QEMU_PID" 2>/dev/null || true
        wait "$QEMU_PID" 2>/dev/null || true
        break
    fi
    if ! kill -0 "$QEMU_PID" 2>/dev/null; then
        echo "QEMU exited early"
        break
    fi
done

# Kill QEMU if still running
kill "$QEMU_PID" 2>/dev/null || true
wait "$QEMU_PID" 2>/dev/null || true

# Display captured output (strip ANSI for readability)
echo "=== CAPTURED OUTPUT (ANSI stripped) ==="
sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' "$OUTFILE" | sed 's/\x1b\[2J//g'
echo "=== END ==="

# Check for expected strings
echo ""
echo "=== VERIFICATION ==="
grep -q "Initializing agent runtime" "$OUTFILE" && echo "Line 1 (Initializing agent runtime): OK" || echo "Line 1: FAIL"
grep -q "Loading data layer" "$OUTFILE" && echo "Line 2 (Loading data layer): OK" || echo "Line 2: FAIL"
grep -q "Starting services" "$OUTFILE" && echo "Line 3 (Starting services): OK" || echo "Line 3: FAIL"
grep -q "AgentOS ready" "$OUTFILE" && echo "Line 4 (AgentOS ready): OK" || echo "Line 4: FAIL"
grep -q "Welcome to AgentOS" "$OUTFILE" && echo "Welcome message: OK" || echo "Welcome message: FAIL"

if [ "$BOOT_MS" -gt 0 ] && [ "$BOOT_MS" -lt 60000 ]; then
    echo "Boot time: ${BOOT_MS}ms - PASSES BOOT-04 (<60s)"
    if [ "$BOOT_MS" -lt 10000 ]; then
        echo "Boot time: PASSES ROADMAP target (<10s with KVM)"
    else
        echo "Boot time: Exceeds ROADMAP aspirational target of 10s (kernel optimization may help)"
    fi
else
    echo "Boot time: ${BOOT_MS}ms"
fi
