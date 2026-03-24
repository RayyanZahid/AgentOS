#!/bin/bash
# scripts/build.sh -- AgentOS build pipeline
# Run from WSL2: ./scripts/build.sh [full|quick|run|go]
#
# Modes:
#   full  - First-time build: Go binary + full buildroot (30-60 min)
#   quick - Iteration: Go binary + rootfs rebuild only (seconds)
#   run   - Launch QEMU with existing image (instant)
#   go    - Build Go binary only, no QEMU (seconds)
set -e

# Auto-detect project root (parent of scripts/)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILDROOT_DIR="$HOME/buildroot"
OVERLAY_DIR="$PROJECT_ROOT/buildroot/overlay"
GO_BINARY="$OVERLAY_DIR/usr/bin/agentos"

# Colors for build output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

info() { echo -e "${GREEN}==> $1${NC}"; }
warn() { echo -e "${YELLOW}==> WARNING: $1${NC}"; }
error() { echo -e "${RED}==> ERROR: $1${NC}"; exit 1; }

check_deps() {
    command -v go >/dev/null 2>&1 || error "Go not found. Install Go first."
    command -v qemu-system-x86_64 >/dev/null 2>&1 || error "QEMU not found. Install qemu-system-x86."
    [ -d "$BUILDROOT_DIR" ] || error "Buildroot not found at $BUILDROOT_DIR. Clone it first."
}

build_go() {
    info "Building Go binary (CGO_ENABLED=0 GOOS=linux GOARCH=amd64)..."
    mkdir -p "$(dirname "$GO_BINARY")"
    cd "$PROJECT_ROOT"
    CGO_ENABLED=0 GOOS=linux GOARCH=amd64 \
        go build -ldflags="-s -w" -o "$GO_BINARY" ./cmd/agentos

    # Verify static linking (BOOT-03)
    if ! file "$GO_BINARY" | grep -q "statically linked"; then
        error "Binary is NOT statically linked! Check CGO_ENABLED=0."
    fi

    chmod +x "$GO_BINARY"
    local size=$(ls -lh "$GO_BINARY" | awk '{print $5}')
    info "Go binary built: $size (statically linked)"
}

build_rootfs() {
    info "Rebuilding rootfs image (overlay injection)..."
    cd "$BUILDROOT_DIR"
    make -j$(nproc) 2>&1 | tail -5
    info "Rootfs rebuilt."
}

build_full() {
    info "Full buildroot build (this takes 30-60 minutes on first run)..."
    cd "$BUILDROOT_DIR"

    # Apply custom defconfig if not already configured
    if [ ! -f "$BUILDROOT_DIR/.config" ]; then
        if [ -f "$PROJECT_ROOT/buildroot/configs/agentos_defconfig" ]; then
            info "Applying agentos_defconfig..."
            cp "$PROJECT_ROOT/buildroot/configs/agentos_defconfig" "$BUILDROOT_DIR/configs/"
            make agentos_defconfig
        else
            warn "No agentos_defconfig found. Using qemu_x86_64_defconfig."
            make qemu_x86_64_defconfig
        fi
    fi

    make -j$(nproc)
    info "Full build complete."
}

run_qemu() {
    local BZIMAGE="$BUILDROOT_DIR/output/images/bzImage"
    local ROOTFS="$BUILDROOT_DIR/output/images/rootfs.ext2"

    [ -f "$BZIMAGE" ] || error "bzImage not found at $BZIMAGE. Run build first."
    [ -f "$ROOTFS" ] || error "rootfs.ext2 not found at $ROOTFS. Run build first."

    info "Launching QEMU (2G RAM, 2 cores, KVM)..."
    info "Exit with Ctrl+A then X"
    echo ""

    qemu-system-x86_64 \
        -M pc \
        -kernel "$BZIMAGE" \
        -drive "file=$ROOTFS,if=virtio,format=raw" \
        -append "rootwait root=/dev/vda quiet loglevel=0 console=ttyS0" \
        -nographic \
        -m 2G \
        -smp 2 \
        -enable-kvm \
        -net nic,model=virtio \
        -net user
}

# Main
check_deps

case "${1:-quick}" in
    full)
        build_go
        build_full
        run_qemu
        ;;
    quick)
        build_go
        build_rootfs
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
        echo ""
        echo "Modes:"
        echo "  full   First-time: Go + full buildroot build + QEMU (30-60 min)"
        echo "  quick  Iteration: Go + rootfs rebuild + QEMU (seconds)"
        echo "  run    Launch QEMU with existing image"
        echo "  go     Build Go binary only (no QEMU)"
        exit 1
        ;;
esac
