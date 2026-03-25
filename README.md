# AgentOS

**The operating system where AI agents are the primary abstraction — not processes, not apps, not windows.**

Your computer is the most powerful tool ever created, and you spend 80% of your time on it doing things a machine should do for you. Every existing OS was designed in 1984 around the same assumption: *a human sits at a screen, moves a cursor, clicks things.*

AgentOS throws all of that away. There is no desktop. No file manager. No app icons. No taskbar. There is just you and your AI — and it runs everything.

---

## The Bet

Every other company is building AI as an app — a chatbot in a browser tab, a copilot sidebar, a "computer use" agent that squints at your screen.

AgentOS bets that the right abstraction isn't AI-as-app. **It's AI-as-OS.** When the AI IS the operating system, every layer of indirection — browsers, GUIs, file managers, notification centers — becomes unnecessary overhead.

**The computer should work for you. Not the other way around.**

---

## What It Does

- **Boots into an AI-native environment** where the agent IS the interface — not an app running on top of an old OS
- **Replaces the filesystem** with a semantic data layer where data is found by meaning, not by folder path
- **Runs multiple AI agents continuously** — building projects, processing email, monitoring health, tracking finances — in parallel, 24/7
- **Gives agents direct programmatic access** to everything (APIs, CLIs, system calls) — never pixel-scraping, never browser automation
- **Manages unlimited projects simultaneously** — each project gets its own agent that writes code, reviews PRs, deploys, and handles issues autonomously
- **Integrates your entire digital life** — email, calendar, messages, health wearables, finances, smart home — into one unified intelligence
- **Implements tiered autonomy** — routine tasks happen silently, moderate actions notify, sensitive actions require approval, dangerous actions are blocked
- **Delivers a morning briefing** — what happened overnight, what needs you today, what agents are handling

## What It Is NOT

- Not a Linux distro with AI tools installed
- Not a chatbot with system access
- Not a virtual assistant app running on someone else's OS
- Not a shell replacement or terminal emulator
- Not competing on UI polish — competing on **fundamental paradigm shift**

---

## Architecture

AgentOS is built as an 8-layer vertical stack, compiled into a **single static Go binary** that boots directly from a minimal Linux kernel:

```
 Layer 7: Meta-Agent          — intent routing, cross-domain reasoning, strategic advisor
 Layer 6: Human Interface     — conversational shell (Bubble Tea TUI), dashboard, focus mode
 Layer 5: Life Management     — health engine, financial engine, time & relationship tracking
 Layer 4: Project Engine      — multi-project orchestration, GSD lifecycle, autonomous coding
 Layer 3: Integration Layer   — email, calendar, git, cloud, finance, health, smart home APIs
 Layer 2: Semantic Data Layer — content-addressed storage, vector search, temporal awareness
 Layer 1: Agent Runtime       — goroutine-based agents, NATS message bus, LLM gateway, budgets
 Layer 0: Hardware Abstraction — stripped Linux kernel via Buildroot, BusyBox init, QEMU
```

### Key Design Decisions

| Decision | Why |
|----------|-----|
| **Single static Go binary** | `CGO_ENABLED=0` — zero dependencies, instant deployment, one file = entire OS |
| **Agents as goroutines** | 2-4KB each vs 30MB per process — thousands run concurrently |
| **BusyBox init as PID 1** | Auto-restarts the Go binary on crash — kernel never panics |
| **Embedded NATS message bus** | All inter-agent communication with full audit trail, no external daemon |
| **Pre-computed embeddings** | Demo-speed semantic search — loads instantly on boot |
| **Keyword-based intent routing** | Faster and cheaper than LLM classification for MVP |

### Why Go?

- Static binary cross-compilation (`CGO_ENABLED=0`)
- Official Anthropic SDK (`anthropic-sdk-go`)
- Goroutines are the perfect agent primitive (lightweight, concurrent, idiomatic)
- NATS embeds natively in Go
- LLM latency (100ms-2s) dominates — CPU throughput is irrelevant
- Hackathon velocity — ship fast, ship correct

---

## Tech Stack

| Component | Technology | Rationale |
|-----------|-----------|-----------|
| Language | **Go 1.24** | Static binaries, goroutines, official Anthropic SDK |
| OS Build | **Buildroot 2025.02** | Minimal embedded Linux, boots in seconds |
| VM Target | **QEMU 9.x** | Safe dev/demo environment with KVM/WHPX acceleration |
| Init | **BusyBox** | 50KB, supervises Go binary with `::respawn::` |
| LLM | **Claude (anthropic-sdk-go)** | Type-safe, streaming, cost tracking |
| Message Bus | **NATS (embedded)** | Pub/sub + persistence, zero config |
| Database | **SQLite (pure Go)** | FTS5 full-text search, no CGO |
| Vector Search | **chromem-go** | Pure Go, in-memory, swappable for Qdrant |
| Content Hash | **BLAKE3** | Fast, parallelizable content addressing |
| TUI | **Bubble Tea v2** | Elm Architecture, Charmbracelet ecosystem |
| Logging | **zerolog** | Zero-allocation structured JSON |

---

## Project Structure

```
agentos/
├── cmd/agentos/main.go           # Entry point — boot sequence + signal handling
├── internal/boot/loading.go      # Green-on-black boot loading sequence
├── buildroot/
│   ├── configs/agentos_defconfig  # Buildroot config (virtio, FUSE, FTS5)
│   └── overlay/                   # Filesystem overlay injected into rootfs
│       ├── etc/inittab           # BusyBox init (respawn Go binary on crash)
│       └── usr/bin/agentos       # Compiled binary target
├── scripts/
│   ├── build.sh                  # Build pipeline (full|quick|run|go)
│   └── run-qemu.sh              # Launch QEMU with built image
├── .planning/                    # Phase planning, research, and verification
│   ├── PROJECT.md               # Project definition & architectural decisions
│   ├── ROADMAP.md               # 10-phase development roadmap
│   ├── REQUIREMENTS.md          # 72 mapped requirements
│   └── phases/                  # Per-phase plans and verification reports
└── go.mod
```

---

## Getting Started

### Prerequisites

- **Go 1.24+**
- **QEMU 9.x** with KVM (Linux) or WHPX (Windows) acceleration
- **Buildroot 2025.02+** (for full image builds)

### Build the Go Binary

```bash
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -ldflags="-s -w" -o agentos ./cmd/agentos
```

### Build the Full QEMU Image

```bash
# First time (~30-60 min — builds entire Linux + rootfs)
./scripts/build.sh full

# Quick rebuild (Go binary + rootfs only, seconds)
./scripts/build.sh quick
```

### Boot

```bash
./scripts/build.sh run
```

Or manually:

```bash
qemu-system-x86_64 \
  -kernel buildroot/output/images/bzImage \
  -hda buildroot/output/images/rootfs.ext2 \
  -append "root=/dev/sda rw console=ttyS0" \
  -enable-kvm \
  -nographic \
  -m 2G
```

### What You'll See

```
> Initializing agent runtime...
> Loading data layer...
> Starting services...
> AgentOS ready.

Welcome to AgentOS.
```

Boot-to-ready in under 10 seconds with KVM acceleration.

---

## Roadmap

| Phase | Name | Status |
|-------|------|--------|
| 1 | Bootable System Foundation | **Complete** |
| 2 | Agent Runtime Core | Planned |
| 3 | Message Bus & LLM Gateway | Planned |
| 4 | Conversational Shell | Planned |
| 5 | Semantic Data Layer | Planned |
| 6 | Mock Integrations | Planned |
| 7 | Domain Agents & Morning Briefing | Planned |
| 8 | Tiered Autonomy | Planned |
| 9 | Inter-Agent Communication | Planned |
| 10 | Error Hardening & Demo Polish | Planned |

**Phase 7 = 50% Demo Milestone** — morning briefing aggregates email, calendar, health, and finance from parallel agents.

**Phase 10 = Ship** — bulletproof demo with cached fallbacks and backup video.

---

## Demo Success Criteria

The hackathon demo succeeds when:

1. QEMU boots in **under 10 seconds**, shows green "AgentOS ready" message
2. Conversational shell responds to **natural language commands**
3. Morning briefing aggregates all domains in **under 60 seconds from cold boot**
4. User asks follow-up questions answered by **domain-specific agents**
5. Tiered autonomy is **visually demonstrated** (all 4 tiers)
6. **Zero crashes** — the demo runs reliably 3+ times in a row

---

## Safety & Cost Controls

AgentOS takes AI safety seriously at the infrastructure level:

- **Per-agent token budgets** with hard limits — no runaway $47K API bills
- **5-turn conversation limits** per agent interaction
- **Circuit breakers** that kill misbehaving agents
- **4-tier autonomy model**: silent → notify → approve → block
- **Capability permissions** — agents can only access what they're explicitly granted
- **All data stays local** by default — cloud sync is opt-in and encrypted

---

## Contributing

This project is in active development for a hackathon. If you're interested in the vision of AI-native operating systems, feel free to explore the code and open issues.

---

## License

MIT

---

*Built with the conviction that the age of pointing and clicking is over.*
