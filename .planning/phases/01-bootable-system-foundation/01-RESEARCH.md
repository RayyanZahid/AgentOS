# Phase 1: Bootable System Foundation - Research

**Researched:** 2026-03-24
**Domain:** Buildroot embedded Linux, QEMU virtualization, Go static binary cross-compilation, BusyBox init supervision
**Confidence:** HIGH

## Summary

Phase 1 establishes the bootable foundation: a minimal buildroot Linux image that boots in QEMU, runs a supervised static Go binary, and presents no user-visible Linux artifacts. The technical domain is well-understood with comprehensive official documentation. Buildroot's `qemu_x86_64_defconfig` provides a known-good starting point; the Go binary is cross-compiled from Windows with `CGO_ENABLED=0` and injected via rootfs overlay; BusyBox init supervises the binary with automatic restart on crash.

The development environment is confirmed: WSL2 Ubuntu is running on the dev machine (Intel i9-9900K, 16 cores) with `/dev/kvm` available, meaning KVM-accelerated QEMU boots are achievable inside WSL2. Go cross-compilation happens from Windows (fastest iteration), while buildroot compilation and QEMU execution happen inside WSL2. The build pipeline must bridge both environments with a single-command workflow.

**Primary recommendation:** Build everything inside WSL2 (buildroot + QEMU + Go cross-compilation). Use the official buildroot `qemu_x86_64_defconfig` as the baseline, strip the kernel config to virtio-only, customize BusyBox inittab for silent boot with respawn supervision, inject the Go binary via `BR2_ROOTFS_OVERLAY`, and verify boot-to-Go-binary in under 10 seconds with KVM acceleration. Lock the buildroot config before moving to Phase 2.

<user_constraints>

## User Constraints (from CONTEXT.md)

### Locked Decisions
- Progressive loading text appears during boot -- real status messages from actual init steps
- Hybrid timing: real status triggers but with minimum 300ms display per line (so they don't flash by)
- Terminal green text on black background -- classic hacker/OS aesthetic, signals "this is not a normal app"
- Phase 1 Go binary includes a minimal loading sequence (3-4 lines) to prove the visual boot experience end-to-end
- Example lines: "Initializing agent runtime...", "Loading data layer...", "Starting services...", "AgentOS ready."
- QEMU VM gets 2 GB RAM and 2 CPU cores
- Demo will run on this Windows 11 machine (same as dev machine)
- Hyper-V status is unknown -- must verify during Phase 1
- If WHPX unavailable: fallback is WSL2 nested KVM or software emulation + pre-recorded backup video
- Buildroot runs in WSL2 (Ubuntu) -- native Linux toolchain
- Go binary cross-compiled from Windows (`GOOS=linux GOARCH=amd64 CGO_ENABLED=0`) -- fastest iteration loop
- Automated build pipeline: one command does Go build -> inject into rootfs overlay -> buildroot make -> QEMU launch
- QEMU host: try both Windows (WHPX) and WSL2 (KVM) during Phase 1, pick whichever gives faster boot
- Build script should support quick iteration (rebuild only Go binary + overlay) vs full rebuild (entire buildroot image)

### Claude's Discretion
- Exact buildroot defconfig customizations beyond the baseline `qemu_x86_64_defconfig`
- Kernel config stripping details (which virtio drivers to keep)
- BusyBox init `/etc/inittab` specifics
- Boot parameter tuning (`quiet`, `lpj=`, etc.)
- Go binary project structure and module naming
- Makefile vs shell script for build automation

### Deferred Ideas (OUT OF SCOPE)
None -- discussion stayed within phase scope

</user_constraints>

<phase_requirements>

## Phase Requirements

| ID | Description | Research Support |
|----|-------------|-----------------|
| BOOT-01 | System boots in QEMU from buildroot Linux image with custom minimal kernel (virtio only) | Buildroot `qemu_x86_64_defconfig` base config verified; default kernel is 6.18.7; kernel config stripping strategy documented; QEMU launch command from official readme verified |
| BOOT-02 | BusyBox init runs as PID 1 and supervises the agent runtime binary with auto-restart on crash | Default buildroot inittab syntax verified; `::respawn:` directive documented; PID 1 zombie reaping and signal handling requirements researched |
| BOOT-03 | Agent runtime is a single static Go binary (CGO_ENABLED=0) injected via rootfs overlay | Go 1.26.1 is current stable; `CGO_ENABLED=0 GOOS=linux GOARCH=amd64` cross-compilation verified; `BR2_ROOTFS_OVERLAY` injection mechanism documented |
| BOOT-04 | System boots to conversational shell in under 60 seconds with KVM acceleration | KVM available at `/dev/kvm` in WSL2 confirmed on dev machine; boot time budget analyzed (kernel 2-5s + init <1s + Go binary <500ms); WHPX as Windows-native alternative researched |
| BOOT-05 | Linux boot process is invisible to user -- no login prompt, no kernel messages (quiet boot) | Kernel `quiet` parameter suppresses console messages; `loglevel=0` after `quiet` for maximum suppression; BusyBox inittab getty lines must be removed; `-nographic` QEMU flag with `console=ttyS0` for serial-only output |
| BOOT-06 | KVM/WHPX hardware acceleration is verified and working on development machine | WSL2 Ubuntu has `/dev/kvm` available (Intel i9-9900K with VT-x); WHPX requires Windows Hypervisor Platform feature; both paths must be tested |
| BOOT-07 | ccache is enabled in buildroot configuration for fast rebuilds | `BR2_CCACHE=y` in Build options; cache stored in `$HOME/.buildroot-ccache`; must purge if toolchain changes |

</phase_requirements>

## Standard Stack

### Core

| Component | Version | Purpose | Why Standard | Confidence |
|-----------|---------|---------|--------------|------------|
| Buildroot | 2026.02 (latest) or 2025.02 | Minimal Linux build system for QEMU target | Official `qemu_x86_64_defconfig` provides bootable baseline in minutes; standard tool for custom embedded Linux | HIGH |
| Linux Kernel | 6.18.7 (buildroot default) | Hardware abstraction layer | Bundled with buildroot defconfig; do NOT override version unless necessary | HIGH |
| BusyBox | buildroot default | Minimal userspace (init, mount, sh) | ~2MB total; provides PID 1 init with respawn; no alternative needed | HIGH |
| QEMU | 8.2.2 (Ubuntu WSL2 apt) | Development and demo VM | Available via `apt install qemu-system-x86`; supports KVM acceleration in WSL2 | HIGH |
| Go | 1.26.1 (current stable) | Cross-compile static agent binary | `CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build` produces single static ELF binary from Windows or WSL2 | HIGH |

### Supporting

| Tool | Version | Purpose | When to Use |
|------|---------|---------|-------------|
| ccache | buildroot-bundled | Compiler cache for buildroot rebuilds | Always enabled; `BR2_CCACHE=y` |
| make | system | Build orchestration | Buildroot's primary build tool |
| file | system | Verify static linking | Run `file <binary>` after every build to confirm "statically linked" |
| bash/sh scripts | N/A | Build automation | Single-command build pipeline bridging Windows Go build and WSL2 buildroot |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| Buildroot | Yocto/OpenEmbedded | Yocto is more powerful but vastly more complex; buildroot is the right tool for a minimal QEMU target |
| BusyBox init | systemd | systemd adds 5-15s boot overhead and hundreds of dependencies; BusyBox init is ~50KB and boots in <1s |
| BusyBox init | s6/s6-rc | s6 is elegant but unnecessary complexity for a single supervised binary; BusyBox init is already in buildroot |
| ext2 rootfs | initramfs (cpio) | initramfs loads entirely into RAM (faster boot) but consumes RAM; ext2 is the buildroot default and adequate |
| QEMU in WSL2 | QEMU on Windows (WHPX) | WHPX avoids WSL2 overhead but may have compatibility issues; try both, pick faster |

**Installation (WSL2 Ubuntu):**
```bash
# QEMU and build dependencies
sudo apt update && sudo apt install -y \
  qemu-system-x86 \
  build-essential \
  gcc g++ \
  libncurses-dev \
  unzip bc \
  cpio rsync \
  wget curl \
  file

# Buildroot (clone into WSL2 filesystem, NOT /mnt/c/)
cd ~
git clone https://gitlab.com/buildroot.org/buildroot.git
cd buildroot
git checkout 2025.02  # or latest stable tag
```

**Go Installation (Windows):**
```bash
# Download from https://go.dev/dl/ -- Go 1.26.1 for Windows amd64
# Or via winget:
winget install GoLang.Go
```

**Go Installation (WSL2 alternative):**
```bash
# If building Go binary from WSL2 instead of Windows
wget https://go.dev/dl/go1.26.1.linux-amd64.tar.gz
sudo tar -C /usr/local -xzf go1.26.1.linux-amd64.tar.gz
export PATH=$PATH:/usr/local/go/bin
```

## Architecture Patterns

### Recommended Project Structure

```
hackathonAgentOS/
  cmd/
    agentos/
      main.go              # Entry point for the agent binary
  internal/
    boot/
      loading.go           # Boot loading sequence display
  buildroot/
    configs/
      agentos_defconfig    # Custom buildroot defconfig (saved via make savedefconfig)
    overlay/
      etc/
        inittab            # Custom BusyBox inittab (respawn agent binary)
        init.d/
          rcS              # Minimal init script (mount filesystems, suppress output)
      usr/
        bin/
          agentos          # <- Go binary injected here by build script
    patches/               # Any kernel or package patches
  scripts/
    build.sh               # Full build: Go + buildroot + QEMU launch
    rebuild-go.sh          # Quick iteration: Go build + overlay inject only
    run-qemu.sh            # Launch QEMU with correct flags
  go.mod
  go.sum
```

### Pattern 1: Rootfs Overlay Injection

**What:** The Go binary is built externally and placed in a buildroot rootfs overlay directory. When buildroot builds the root filesystem, the overlay is copied on top, placing the binary at `/usr/bin/agentos`.

**When to use:** Every time the Go binary is rebuilt. The overlay injection does NOT trigger a full buildroot rebuild -- only the root filesystem image is regenerated.

**Why it matters:** This is the critical optimization that makes iteration fast. A full buildroot build takes 30-60 minutes. An overlay-only rebuild takes seconds.

```bash
# Quick rebuild: Go binary + rootfs image only (seconds, not minutes)
# From Windows:
set CGO_ENABLED=0
set GOOS=linux
set GOARCH=amd64
go build -ldflags="-s -w" -o buildroot/overlay/usr/bin/agentos ./cmd/agentos

# From WSL2: regenerate rootfs image with new overlay
cd ~/buildroot
make  # Only rebuilds rootfs since only overlay changed
```

**Important:** When `BR2_ROOTFS_MERGED_USR` is enabled (check the defconfig), binaries must go in `/usr/bin/`, not `/bin/`. The default `qemu_x86_64_defconfig` uses merged usr.

### Pattern 2: BusyBox Init with Respawn Supervision

**What:** BusyBox init (PID 1) runs a minimal sysinit sequence, then spawns the Go binary with `::respawn:`. If the Go binary exits for any reason (crash, panic, clean exit), init automatically restarts it.

**When to use:** Always. The Go binary must NEVER be PID 1 directly.

**Why it matters:** PID 1 has kernel-mandated responsibilities: zombie reaping (calling `waitpid` on orphaned children) and signal handling (kernel does not deliver SIGTERM to PID 1 unless it explicitly registers a handler). If PID 1 crashes, the kernel panics. BusyBox init is battle-tested for this; the Go binary is not.

**Custom inittab:**
```
# /etc/inittab -- AgentOS custom
# Minimal sysinit: mount filesystems, set hostname
::sysinit:/bin/mount -t proc proc /proc
::sysinit:/bin/mount -o remount,rw /
::sysinit:/bin/mkdir -p /dev/pts /dev/shm
::sysinit:/bin/mount -a

# Launch the agent binary with respawn -- auto-restart on crash
# Use console (ttyS0 in -nographic mode) for I/O
::respawn:/usr/bin/agentos

# Clean shutdown
::shutdown:/bin/umount -a -r
```

**Critical omissions from default inittab:**
- NO getty lines (no login prompt)
- NO `/etc/init.d/rcS` (or make it empty/minimal)
- NO `swapon` (no swap in 2GB VM)
- NO hostname setting (unnecessary)
- NO `/dev/fd` symlinks (unnecessary)

### Pattern 3: Silent Boot via Kernel Parameters

**What:** Kernel command-line parameters suppress all console output during boot, making Linux invisible to the user.

**Parameters:**
```
quiet loglevel=0 root=/dev/vda rootwait console=ttyS0
```

- `quiet` -- Suppresses most kernel log messages
- `loglevel=0` -- After `quiet`, sets log level to KERN_EMERG only (critical errors)
- `root=/dev/vda` -- Root device (virtio block device in QEMU)
- `rootwait` -- Wait for root device to appear (prevents race condition)
- `console=ttyS0` -- Direct console to serial port (required for `-nographic` mode)

**Optional boot time optimization:**
- `lpj=<value>` -- Preset loops_per_jiffy to skip calibration delay (~25ms savings on x86). Determine the value by booting once without it and reading the dmesg output: "Calibrating delay loop... X BogoMIPS (lpj=Y)". Use Y as the preset value.

### Pattern 4: Green-on-Black Terminal Aesthetic

**What:** The Go binary outputs ANSI escape codes for green text on black background, creating the "hacker OS" aesthetic specified in the context.

**Example:**
```go
const (
    green = "\033[32m"
    reset = "\033[0m"
    clear = "\033[2J\033[H"
)

func printLoading(msg string) {
    fmt.Printf("%s%s%s\n", green, msg, reset)
    time.Sleep(300 * time.Millisecond) // minimum display time per line
}

func main() {
    fmt.Print(clear) // Clear any residual boot text
    printLoading("Initializing agent runtime...")
    printLoading("Loading data layer...")
    printLoading("Starting services...")
    printLoading("AgentOS ready.")
    // Block forever (or enter main loop)
    select {}
}
```

### Anti-Patterns to Avoid

- **Making the Go binary PID 1:** Kernel panics on crash, zombie accumulation, signal handling issues. Always use BusyBox init as PID 1.
- **Building Go binary with CGO:** Breaks static linking, binary won't run in minimal rootfs. Always build with `CGO_ENABLED=0`.
- **Modifying kernel config during feature development:** Triggers full 30-60 minute buildroot rebuild. Lock kernel config in Phase 1.
- **Storing buildroot working directory on /mnt/c/ (Windows filesystem) in WSL2:** Massive I/O performance penalty (10-50x slower). Always use native WSL2 filesystem (e.g., `~/buildroot`).
- **Using systemd instead of BusyBox init:** Adds 5-15 seconds boot time and hundreds of dependencies. BusyBox init is sufficient for a single supervised binary.
- **Leaving getty lines in inittab:** Creates a visible "login:" prompt that breaks the "no visible Linux" requirement.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Process supervision | Custom Go supervisor/watchdog | BusyBox init `::respawn:` | Init handles zombie reaping, signal forwarding, and crash restart; custom code won't handle PID 1 edge cases |
| Kernel configuration | Custom kernel from scratch | Buildroot `qemu_x86_64_defconfig` + strip | The defconfig includes all necessary virtio drivers; stripping is easier than building from scratch |
| Cross-compilation toolchain | Manual cross-toolchain setup | Go's built-in cross-compilation | `GOOS=linux GOARCH=amd64` just works; Go handles everything internally |
| Root filesystem | Manual rootfs assembly | Buildroot rootfs generation + overlay | Buildroot handles device nodes, permissions, init scripts, library dependencies |
| Boot splash/loading screen | Complex framebuffer graphics | ANSI escape codes on serial console | Serial console with ANSI codes is simple, reliable, and achieves the green-on-black aesthetic |

## Common Pitfalls

### Pitfall 1: Buildroot Full Rebuild Trap
**What goes wrong:** Any kernel config or toolchain change triggers a full 30-60 minute rebuild. Developers waste hours in rebuild loops.
**Why it happens:** Buildroot does not detect which packages need rebuilding when configuration changes. It rebuilds everything.
**How to avoid:** (1) Lock the defconfig in Phase 1 -- create `agentos_defconfig`, save it, never modify it during later phases. (2) Enable ccache (`BR2_CCACHE=y`). (3) For Go binary changes, only the rootfs overlay changes -- buildroot rebuilds only the filesystem image, not the entire toolchain.
**Warning signs:** Build takes >5 minutes for a config-only change.

### Pitfall 2: CGO Hidden Dependencies
**What goes wrong:** A Go library silently uses CGO. The binary compiles fine on the dev machine (which has libc) but crashes in buildroot with "No such file or directory" (the dynamic linker error, not a missing file).
**Why it happens:** `mattn/go-sqlite3` and `os/user` package are common offenders. They pull in C dependencies.
**How to avoid:** (1) Build with `CGO_ENABLED=0` from day one. (2) After every build, run `file <binary>` and verify "statically linked". (3) In Phase 1, the Go binary has zero dependencies beyond the standard library, so this is automatically safe. Guard against regressions when adding dependencies in later phases.
**Warning signs:** `file` output shows "dynamically linked" or "interpreter /lib64/ld-linux-x86-64.so.2".

### Pitfall 3: WSL2 Filesystem Performance
**What goes wrong:** Buildroot source or output directories are on the Windows filesystem (`/mnt/c/...`). Build times are 10-50x slower due to the 9P filesystem bridge between WSL2 and Windows.
**Why it happens:** WSL2 accesses Windows drives via a slow 9P protocol. The native ext4 filesystem inside WSL2 is fast; `/mnt/c/` is not.
**How to avoid:** All buildroot work happens on the native WSL2 filesystem (`~/buildroot`). The Go source code can live on Windows (`/mnt/c/...`) for IDE access, but the compiled binary must be copied to the WSL2 overlay directory.
**Warning signs:** `make` takes 2+ hours for first buildroot build (should be 30-60 minutes on native WSL2 filesystem).

### Pitfall 4: KVM Permission Denied
**What goes wrong:** QEMU starts but without KVM acceleration because the user is not in the `kvm` group. Boot time balloons from 5 seconds to 60+ seconds.
**Why it happens:** `/dev/kvm` has permissions `crw-rw---- root kvm`. The WSL2 user must be in the `kvm` group.
**How to avoid:** `sudo usermod -aG kvm $USER` then restart WSL2. Verify with `qemu-system-x86_64 -accel help` showing "kvm" in the list.
**Warning signs:** QEMU prints "Could not access KVM kernel module" or boot takes >15 seconds.

### Pitfall 5: Missing Console Output in -nographic Mode
**What goes wrong:** QEMU is launched with `-nographic` but the kernel command line does not include `console=ttyS0`. The Go binary's stdout goes nowhere. The terminal appears blank.
**Why it happens:** In `-nographic` mode, QEMU redirects the serial port to the host terminal. But the guest kernel must be told to use `ttyS0` as the console device. Without this, kernel and application output go to the virtual VGA framebuffer (which is not displayed in `-nographic` mode).
**How to avoid:** Always include `console=ttyS0` in the kernel `append` line. The official buildroot readme for qemu_x86_64 shows `console=tty1 console=ttyS0` -- keep `ttyS0` as the last console (Linux uses the last one for stdout).
**Warning signs:** Terminal shows nothing after QEMU starts; Ctrl+A then X is the only way to exit.

### Pitfall 6: Respawn Loop Without Rate Limiting
**What goes wrong:** The Go binary has a bug causing immediate crash on startup. BusyBox init respawns it instantly, creating a tight crash-respawn loop that consumes CPU and fills logs.
**Why it happens:** BusyBox init's `::respawn:` has no built-in rate limiting (unlike systemd's `RestartSec`).
**How to avoid:** (1) In the Go binary, add a small startup delay or readiness check before doing anything complex. (2) BusyBox init does have a built-in 5-second delay if a respawned process exits too quickly (exits within 10 seconds of starting), but this is implementation-dependent. (3) Test crash recovery manually: launch binary, kill it, verify init restarts it cleanly.
**Warning signs:** CPU at 100% with repeated short-lived processes.

## Code Examples

### Example 1: Minimal Phase 1 Go Binary

```go
// cmd/agentos/main.go
package main

import (
    "fmt"
    "os"
    "os/signal"
    "syscall"
    "time"
)

const (
    green = "\033[32m"
    bold  = "\033[1m"
    reset = "\033[0m"
    clear = "\033[2J\033[H"
)

func printStatus(msg string) {
    fmt.Printf("%s%s> %s%s\n", green, bold, msg, reset)
    time.Sleep(300 * time.Millisecond)
}

func main() {
    // Clear screen of any residual boot messages
    fmt.Print(clear)

    // Progressive loading sequence (user-facing boot experience)
    printStatus("Initializing agent runtime...")
    printStatus("Loading data layer...")
    printStatus("Starting services...")
    printStatus("AgentOS ready.")

    fmt.Printf("\n%sWelcome to AgentOS.%s\n\n", green, reset)

    // Handle signals for clean shutdown
    sigChan := make(chan os.Signal, 1)
    signal.Notify(sigChan, syscall.SIGTERM, syscall.SIGINT)

    // Block until signal received
    sig := <-sigChan
    fmt.Printf("\n%sShutting down (received %s)...%s\n", green, sig, reset)
}
```

### Example 2: Custom BusyBox inittab

```
# /etc/inittab -- AgentOS
# BusyBox init format: <id>:<runlevels>:<action>:<process>
# runlevels field is ignored by BusyBox init

# Mount essential filesystems
::sysinit:/bin/mount -t proc proc /proc
::sysinit:/bin/mount -o remount,rw /
::sysinit:/bin/mkdir -p /dev/pts /dev/shm
::sysinit:/bin/mount -a

# Launch AgentOS with auto-restart on crash
::respawn:/usr/bin/agentos

# Clean shutdown
::shutdown:/bin/umount -a -r
```

### Example 3: Build Script (WSL2)

```bash
#!/bin/bash
# scripts/build.sh -- Full build pipeline
# Run from WSL2: ./scripts/build.sh [full|quick|run]
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILDROOT_DIR="$HOME/buildroot"
OVERLAY_DIR="$PROJECT_ROOT/buildroot/overlay"
GO_BINARY="$OVERLAY_DIR/usr/bin/agentos"

build_go() {
    echo "==> Building Go binary..."
    cd "$PROJECT_ROOT"
    CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
        go build -ldflags="-s -w" -o "$GO_BINARY" ./cmd/agentos
    file "$GO_BINARY" | grep -q "statically linked" || {
        echo "ERROR: Binary is not statically linked!"
        exit 1
    }
    chmod +x "$GO_BINARY"
    echo "==> Go binary built: $(ls -lh "$GO_BINARY" | awk '{print $5}')"
}

build_rootfs() {
    echo "==> Building rootfs image..."
    cd "$BUILDROOT_DIR"
    make
    echo "==> Rootfs built."
}

run_qemu() {
    echo "==> Launching QEMU..."
    cd "$BUILDROOT_DIR"
    qemu-system-x86_64 \
        -M pc \
        -kernel output/images/bzImage \
        -drive file=output/images/rootfs.ext2,if=virtio,format=raw \
        -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
        -nographic \
        -m 2G \
        -smp 2 \
        -enable-kvm
}

case "${1:-full}" in
    full)
        build_go
        build_rootfs
        run_qemu
        ;;
    quick)
        build_go
        build_rootfs  # Only rebuilds rootfs with new overlay
        run_qemu
        ;;
    run)
        run_qemu
        ;;
    go)
        build_go
        ;;
    *)
        echo "Usage: $0 [full|quick|run|go]"
        exit 1
        ;;
esac
```

### Example 4: QEMU Launch Command (Reference)

```bash
# From the official buildroot readme for qemu_x86_64_defconfig:
qemu-system-x86_64 \
    -M pc \
    -kernel output/images/bzImage \
    -drive file=output/images/rootfs.ext2,if=virtio,format=raw \
    -append "rootwait root=/dev/vda console=ttyS0" \
    -serial stdio \
    -net nic,model=virtio \
    -net user

# AgentOS modifications:
qemu-system-x86_64 \
    -M pc \
    -kernel output/images/bzImage \
    -drive file=output/images/rootfs.ext2,if=virtio,format=raw \
    -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
    -nographic \                  # No graphical window; serial to terminal
    -m 2G \                       # 2 GB RAM (user decision)
    -smp 2 \                      # 2 CPU cores (user decision)
    -enable-kvm \                 # KVM acceleration (WSL2 verified)
    -net nic,model=virtio \       # Virtio network (for future phases)
    -net user                     # User-mode networking
```

### Example 5: Buildroot Custom Defconfig Setup

```bash
# One-time setup in WSL2
cd ~/buildroot

# Start from the official QEMU x86_64 base
make qemu_x86_64_defconfig

# Enter menuconfig to customize
make menuconfig
# Changes to make:
#   Build options -> Enable compiler cache (BR2_CCACHE=y)
#   System configuration -> Root filesystem overlay:
#     Set to absolute path of overlay dir (e.g., /home/user/hackathonAgentOS/buildroot/overlay)
#   System configuration -> Root password: (leave empty or set to known value)
#   Kernel -> Custom kernel config: keep default (board/qemu/x86_64/linux.config)
#     NOTE: Kernel stripping is done by editing the linux.config file directly

# Save the customized config
make savedefconfig BR2_DEFCONFIG=$PROJECT_ROOT/buildroot/configs/agentos_defconfig

# First build (30-60 minutes with ccache cold)
make -j$(nproc)
```

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| Buildroot kernel 6.12.x headers | Buildroot kernel 6.18.7 (master branch) | 2026 | The master/latest buildroot uses kernel 6.18.7; stable 2025.02 uses 6.12.x; either works for this project |
| Go 1.23 | Go 1.26.1 (current stable) | Feb 2026 | Project research referenced Go 1.23; current is 1.26.1; no breaking changes for static binary builds |
| QEMU 9.x referenced | QEMU 8.2.2 (Ubuntu WSL2 apt) | N/A | Ubuntu LTS repos ship 8.2.2; adequate for all project needs; can install latest from source if needed |

**Deprecated/outdated from prior research:**
- Prior research mentioned `charm.land/bubbletea/v2` module path -- not relevant for Phase 1 (no TUI yet)
- Prior research mentioned Qdrant/chromem-go -- not relevant for Phase 1 (no data layer yet)

## Dev Machine Environment (Verified)

| Property | Value | Verified |
|----------|-------|----------|
| OS | Windows 11 Pro 10.0.26200 | Yes (from env) |
| CPU | Intel Core i9-9900K @ 3.60GHz (16 logical cores) | Yes (WSL2 /proc/cpuinfo) |
| WSL2 | Ubuntu, Running, Version 2 | Yes (wsl --list) |
| WSL2 Kernel | 6.6.87.2-microsoft-standard-WSL2 | Yes (uname -r) |
| /dev/kvm | Available (crw-rw---- root kvm) | Yes (ls -la /dev/kvm) |
| QEMU (apt) | 8.2.2+ds available | Yes (apt-cache show) |
| Go (Windows) | Not yet installed | Yes (go version failed) |
| Go (WSL2) | Not yet installed | Yes (go version failed) |

**Action items for Phase 1 Wave 0:**
1. Install Go 1.26.x on Windows and/or WSL2
2. Install QEMU in WSL2: `sudo apt install qemu-system-x86`
3. Add user to kvm group: `sudo usermod -aG kvm $USER`
4. Clone buildroot in WSL2 native filesystem: `cd ~ && git clone ...`
5. Test WHPX on Windows (install QEMU for Windows, try `-accel whpx`)

## Kernel Config Stripping Recommendation

The default `board/qemu/x86_64/linux.config` includes drivers not needed for this project. Recommended changes:

**Keep (essential for QEMU + AgentOS):**
- `CONFIG_VIRTIO_PCI=y` -- Virtio PCI transport
- `CONFIG_VIRTIO_BLK=y` -- Virtio block device (root filesystem)
- `CONFIG_VIRTIO_NET=y` -- Virtio network (needed for future API calls)
- `CONFIG_VIRTIO_CONSOLE=y` -- Virtio console
- `CONFIG_EXT4_FS=y` -- Root filesystem (ext2 is a subset of ext4)
- `CONFIG_TMPFS=y` -- /tmp, /run
- `CONFIG_PROC_FS=y`, `CONFIG_SYSFS=y` -- Required by init
- `CONFIG_SERIAL_8250=y`, `CONFIG_SERIAL_8250_CONSOLE=y` -- Serial console for `-nographic`
- `CONFIG_NET=y`, `CONFIG_INET=y`, `CONFIG_PACKET=y` -- Networking stack
- `CONFIG_UNIX=y` -- Unix domain sockets
- `CONFIG_SMP=y` -- Multi-core support (2 CPU cores)
- `CONFIG_CGROUPS=y` -- Keep for future resource management
- `CONFIG_HYPERVISOR_GUEST=y`, `CONFIG_PARAVIRT=y` -- KVM guest optimization

**Remove (not needed for AgentOS in QEMU):**
- `CONFIG_DRM*` -- No graphical display (using `-nographic`)
- `CONFIG_SND*` -- No sound
- `CONFIG_USB*` -- No USB devices in QEMU for this project
- `CONFIG_ATA_PIIX` -- Using virtio for block storage, not IDE
- `CONFIG_8139CP`, `CONFIG_NE2K_PCI` -- Legacy network drivers; using virtio
- `CONFIG_SCSI*` -- Using virtio, not SCSI
- `CONFIG_INPUT_EVDEV` -- No GUI input
- `CONFIG_HW_RANDOM_VIRTIO` -- Can remove module loading

**Add (for future phases):**
- `CONFIG_FUSE_FS=y` -- FUSE support (proactively add now to avoid full rebuild in Phase 6+)

**Important:** Make kernel config changes in Phase 1 and lock them. Do NOT modify kernel config in later phases -- it triggers a full buildroot rebuild.

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Go testing (built-in `go test`) + manual QEMU boot verification |
| Config file | None needed (Go testing is zero-config) |
| Quick run command | `cd $PROJECT_ROOT && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build ./cmd/agentos && file cmd/agentos/agentos` |
| Full suite command | `scripts/build.sh full` (builds + boots + manual verification) |

### Phase Requirements -> Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| BOOT-01 | Buildroot produces bootable QEMU image with minimal kernel | integration (manual) | `cd ~/buildroot && make && ls -la output/images/bzImage output/images/rootfs.ext2` | N/A -- Wave 0 |
| BOOT-02 | BusyBox init respawns Go binary on crash | integration (manual) | Boot QEMU, `kill -9 $(pidof agentos)` from another terminal, verify restart | N/A -- manual |
| BOOT-03 | Go binary is statically linked, injected via overlay | unit (automated) | `file buildroot/overlay/usr/bin/agentos \| grep "statically linked"` | N/A -- Wave 0 |
| BOOT-04 | Boot to Go binary in under 60s with KVM | integration (manual) | `time scripts/run-qemu.sh` (measure wall time to loading sequence) | N/A -- Wave 0 |
| BOOT-05 | No kernel messages or login prompt visible | integration (manual) | Boot QEMU, visually verify no Linux artifacts before green loading text | N/A -- manual |
| BOOT-06 | KVM/WHPX acceleration verified | smoke (automated) | `qemu-system-x86_64 -accel help \| grep kvm` | N/A -- Wave 0 |
| BOOT-07 | ccache enabled in buildroot | unit (automated) | `grep BR2_CCACHE=y ~/buildroot/.config` | N/A -- Wave 0 |

### Sampling Rate
- **Per task commit:** Rebuild Go binary, verify static linking with `file`
- **Per wave merge:** Full QEMU boot test, verify all 5 success criteria
- **Phase gate:** All 5 success criteria verified before `/gsd:verify-work`

### Wave 0 Gaps
- [ ] Install Go 1.26.x (Windows and/or WSL2)
- [ ] Install QEMU in WSL2 (`sudo apt install qemu-system-x86`)
- [ ] Add user to kvm group (`sudo usermod -aG kvm $USER`)
- [ ] Clone buildroot in WSL2 native filesystem
- [ ] Create `cmd/agentos/main.go` -- minimal Go binary
- [ ] Create `go.mod` -- module initialization
- [ ] Create `buildroot/overlay/etc/inittab` -- custom init config
- [ ] Create `scripts/build.sh` -- build automation
- [ ] Verify `make qemu_x86_64_defconfig && make` succeeds in WSL2

## Open Questions

1. **WHPX vs WSL2 KVM: Which is faster?**
   - What we know: WSL2 has KVM confirmed. WHPX availability depends on Windows Hypervisor Platform feature being enabled.
   - What's unclear: Relative boot performance of WHPX (Windows-native QEMU) vs KVM (WSL2 QEMU). WHPX avoids WSL2 overhead but may have its own compatibility issues.
   - Recommendation: Test both during implementation. Default to WSL2 KVM (confirmed working) and try WHPX as an optimization.

2. **Buildroot version: 2025.02 stable vs latest master?**
   - What we know: 2025.02 uses kernel headers 6.12.x. Master uses 6.18.7. Both work for this project.
   - What's unclear: Whether 2025.02 stable has any bugs that matter for our specific use case.
   - Recommendation: Use the latest stable release tag available at implementation time. The defconfig works the same across versions.

3. **Go binary cross-compilation: Windows vs WSL2?**
   - What we know: User decided Go binary cross-compiled from Windows for fastest iteration. Go also works fine in WSL2.
   - What's unclear: Whether the Windows->WSL2 file transfer overhead (copying binary to overlay dir) is faster or slower than building directly in WSL2.
   - Recommendation: Try the Windows approach first (user preference). If file transfer friction is annoying, build in WSL2 instead. The cross-compilation command is identical.

4. **initramfs vs ext2 for root filesystem?**
   - What we know: ext2 is the buildroot default. initramfs (cpio) loads entirely into RAM and can be faster to boot.
   - What's unclear: Whether the boot time difference matters given the 60-second budget (already achievable with ext2 + KVM).
   - Recommendation: Use ext2 (the default). Only switch to initramfs if boot time optimization becomes necessary.

## Sources

### Primary (HIGH confidence)
- [Buildroot `qemu_x86_64_defconfig`](https://github.com/buildroot/buildroot/blob/master/configs/qemu_x86_64_defconfig) -- Verified current config: kernel 6.18.7, ext2 rootfs, virtio drivers
- [Buildroot default BusyBox inittab](https://github.com/buildroot/buildroot/blob/master/package/busybox/inittab) -- Full syntax and default entries verified
- [Buildroot QEMU x86_64 readme.txt](https://github.com/buildroot/buildroot/blob/master/board/qemu/x86_64/readme.txt) -- Official QEMU launch command
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html) -- BR2_ROOTFS_OVERLAY, ccache, build process
- [Go Release History](https://go.dev/doc/devel/release) -- Go 1.26.1 is current stable (released 2026-03-05)
- [Linux Kernel `quiet` and `loglevel` parameters](https://wiki.archlinux.org/title/Silent_boot) -- Console suppression verified
- [Preset LPJ documentation (eLinux)](https://elinux.org/Preset_LPJ) -- loops_per_jiffy boot time optimization: saves ~25ms on x86
- Dev machine WSL2 environment -- KVM at `/dev/kvm`, 16 cores, Ubuntu running (directly verified)

### Secondary (MEDIUM confidence)
- [QEMU + Buildroot Guide (Peter Malmgren)](https://petermalmgren.com/qemu-buildroot/) -- End-to-end tutorial verified against official docs
- [Building Static Go Binaries (Eli Bendersky)](https://eli.thegreenplace.net/2024/building-static-binaries-with-go-on-linux/) -- CGO_ENABLED=0 patterns
- [BusyBox Init System (Foxipex)](https://www.foxipex.com/2024/11/15/busybox-init-system-a-lightweight-approach-to-system-initialization/) -- inittab respawn behavior
- [KVM on WSL2 (GitHub Gist)](https://gist.github.com/startergo/4428c78ace77d229357b4a205f38a57a) -- Nested KVM setup in WSL2
- [QEMU WHPX on Windows (GitHub Gist)](https://gist.github.com/startergo/9a46fec6caf879027518db08a13df503) -- WHPX build and configuration

### Tertiary (LOW confidence)
- WHPX performance compared to KVM on WSL2 -- no direct benchmarks found; must be verified empirically
- BusyBox init respawn rate limiting behavior -- documentation inconsistent; implementation-dependent; must test

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH -- Buildroot, QEMU, Go, BusyBox are all well-documented, stable technologies
- Architecture: HIGH -- BusyBox init + respawn + rootfs overlay is the standard embedded Linux pattern
- Pitfalls: HIGH -- All pitfalls verified from multiple sources and corroborated by project research documents
- Dev environment: HIGH -- Directly verified WSL2, KVM availability, CPU capabilities on the actual machine

**Research date:** 2026-03-24
**Valid until:** 2026-04-24 (stable technologies; 30-day validity)
