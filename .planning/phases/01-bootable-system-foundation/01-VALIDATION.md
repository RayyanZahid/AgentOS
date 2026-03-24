---
phase: 1
slug: bootable-system-foundation
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-03-24
---

# Phase 1 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Go testing (built-in `go test`) + manual QEMU boot verification |
| **Config file** | None needed (Go testing is zero-config) |
| **Quick run command** | `cd $PROJECT_ROOT && CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build ./cmd/agentos && file cmd/agentos/agentos` |
| **Full suite command** | `scripts/build.sh full` (builds + boots + manual verification) |
| **Estimated runtime** | ~30 seconds (Go build) / ~120 seconds (full QEMU boot test) |

---

## Sampling Rate

- **After every task commit:** Rebuild Go binary, verify static linking with `file`
- **After every plan wave:** Full QEMU boot test, verify all 5 success criteria
- **Before `/gsd:verify-work`:** Full suite must be green
- **Max feedback latency:** 30 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 01-01-01 | 01 | 1 | BOOT-01 | integration | `cd ~/buildroot && make && ls -la output/images/bzImage output/images/rootfs.ext2` | N/A -- Wave 0 | ⬜ pending |
| 01-01-02 | 01 | 1 | BOOT-03 | unit | `file buildroot/overlay/usr/bin/agentos \| grep "statically linked"` | N/A -- Wave 0 | ⬜ pending |
| 01-01-03 | 01 | 1 | BOOT-06 | smoke | `qemu-system-x86_64 -accel help \| grep kvm` | N/A -- Wave 0 | ⬜ pending |
| 01-01-04 | 01 | 1 | BOOT-07 | unit | `grep BR2_CCACHE=y ~/buildroot/.config` | N/A -- Wave 0 | ⬜ pending |
| 01-02-01 | 02 | 2 | BOOT-02 | integration | Boot QEMU, kill Go binary, verify auto-restart | N/A -- manual | ⬜ pending |
| 01-02-02 | 02 | 2 | BOOT-04 | integration | `time scripts/run-qemu.sh` (wall time to loading text) | N/A -- Wave 0 | ⬜ pending |
| 01-02-03 | 02 | 2 | BOOT-05 | integration | Boot QEMU, visually verify no Linux artifacts | N/A -- manual | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] Install Go 1.26.x (Windows and/or WSL2)
- [ ] Install QEMU in WSL2 (`sudo apt install qemu-system-x86`)
- [ ] Add user to kvm group (`sudo usermod -aG kvm $USER`)
- [ ] Clone buildroot in WSL2 native filesystem
- [ ] Create `cmd/agentos/main.go` -- minimal Go binary
- [ ] Create `go.mod` -- module initialization
- [ ] Create `buildroot/overlay/etc/inittab` -- custom init config
- [ ] Create `scripts/build.sh` -- build automation
- [ ] Verify `make qemu_x86_64_defconfig && make` succeeds in WSL2

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| No kernel messages visible | BOOT-05 | Visual verification of QEMU console output | Boot QEMU, observe no Linux text before green loading sequence |
| BusyBox respawns Go binary | BOOT-02 | Requires killing process in running QEMU | Boot QEMU, `kill -9 $(pidof agentos)`, verify restart within seconds |
| Boot under 60s | BOOT-04 | Timing measurement of QEMU boot | `time scripts/run-qemu.sh`, verify wall time < 60s |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 30s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
