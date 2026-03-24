# Phase 1: Bootable System Foundation - Context

**Gathered:** 2026-03-24
**Status:** Ready for planning

<domain>
## Phase Boundary

QEMU boots a minimal buildroot Linux image into a supervised Go static binary with no user-visible Linux. The Go binary owns the screen from the moment boot completes. BusyBox init supervises the binary with auto-restart. Linux is Layer 0 — invisible, providing only drivers and process management.

This phase delivers the bootable foundation that all subsequent phases build on. It does NOT include the agent runtime, NATS, TUI framework, or any agent logic — those are Phases 2-4.

</domain>

<decisions>
## Implementation Decisions

### Boot visual experience
- Progressive loading text appears during boot — real status messages from actual init steps
- Hybrid timing: real status triggers but with minimum 300ms display per line (so they don't flash by)
- Terminal green text on black background — classic hacker/OS aesthetic, signals "this is not a normal app"
- Phase 1 Go binary includes a minimal loading sequence (3-4 lines) to prove the visual boot experience end-to-end
- Example lines: "Initializing agent runtime...", "Loading data layer...", "Starting services...", "AgentOS ready."

### VM resources & demo machine
- QEMU VM gets 2 GB RAM and 2 CPU cores
- Demo will run on this Windows 11 machine (same as dev machine)
- Hyper-V status is unknown — must verify during Phase 1
- If WHPX unavailable: fallback is WSL2 nested KVM or software emulation + pre-recorded backup video

### Build workflow on Windows
- Buildroot runs in WSL2 (Ubuntu) — native Linux toolchain
- Go binary cross-compiled from Windows (`GOOS=linux GOARCH=amd64 CGO_ENABLED=0`) — fastest iteration loop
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

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.**

### Project & Requirements
- `.planning/PROJECT.md` -- Core value, constraints, key decisions
- `.planning/REQUIREMENTS.md` -- BOOT-01 through BOOT-07 requirements for this phase
- `.planning/ROADMAP.md` -- Phase 1 success criteria and dependency context

### Research
- `.planning/research/STACK.md` -- Go stack decisions, buildroot version, QEMU version, all library versions
- `.planning/research/ARCHITECTURE.md` -- System architecture, 8-layer model, init system design, boot time budget
- `.planning/research/PITFALLS.md` -- Pitfall #1 (buildroot config hell), #2 (PID 1 design), #5 (boot time), #6 (CGO), #8 (KVM)
- `.planning/research/SUMMARY.md` -- Phase 1 implications, boot time budget breakdown, gaps to address

</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- No existing code — greenfield project

### Established Patterns
- No patterns established yet — Phase 1 sets the foundation for all subsequent phases

### Integration Points
- Phase 1 Go binary is the base that Phase 2 (agent runtime) builds on directly
- The rootfs overlay injection pattern established here is reused every time the Go binary is rebuilt
- Build automation scripts will be used throughout all 10 phases

</code_context>

<specifics>
## Specific Ideas

- Green terminal text aesthetic ("hacker OS" feel) — this should carry forward to the Bubble Tea TUI in Phase 4
- The loading sequence should feel intentional and informative, not like boot messages leaking through
- One command to rebuild and test — hackathon speed demands zero-friction iteration

</specifics>

<deferred>
## Deferred Ideas

None — discussion stayed within phase scope

</deferred>

---

*Phase: 01-bootable-system-foundation*
*Context gathered: 2026-03-24*
