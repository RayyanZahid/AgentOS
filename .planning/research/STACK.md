# Technology Stack

**Project:** AgentOS - AI-Native Operating System
**Researched:** 2026-03-24
**Overall Confidence:** MEDIUM-HIGH

## Critical Decision: Go Over Rust

**Recommendation: Go** as the primary language. This is the most consequential decision for the project.

**Rationale:**

1. **Hackathon velocity.** Go developers are productive in days; Rust's borrow checker adds weeks of learning curve. For a hackathon demo, shipping speed trumps micro-optimization. (HIGH confidence -- multiple 2025/2026 comparison sources agree)

2. **Static binaries for embedded Linux.** `CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build` produces a single static binary that can run as PID 1 or init replacement in buildroot. No libc dependency, no runtime to install. This is exactly what an embedded OS needs. (HIGH confidence -- verified with official Go docs and multiple tutorials)

3. **First-class concurrency for agent runtime.** Goroutines are lightweight (2-4KB stack), cheap to spawn (thousands concurrent), and built into the language. An agent scheduler managing dozens of concurrent agents maps perfectly to goroutines + channels. Rust's async is powerful but requires choosing and configuring an executor (tokio), adding complexity. (HIGH confidence)

4. **Official Anthropic SDK.** Anthropic ships `anthropic-sdk-go` as a GA (General Availability) official SDK. Rust has only community-maintained crates at v0.1.0. For an LLM-centric OS, first-party SDK support matters enormously. (HIGH confidence -- verified on platform.claude.com/docs)

5. **NATS server embeddable in Go.** The NATS message bus server can be embedded directly into a Go process -- no separate daemon needed. This means the agent runtime can include its own message bus without external dependencies. (HIGH confidence -- official NATS documentation)

6. **Mature FUSE libraries.** `hanwen/go-fuse` v2.8.0 is actively maintained, well-documented, and battle-tested. Go's `fuser` equivalent is at the same maturity level as Rust's. (HIGH confidence)

7. **Single binary deployment.** The entire AgentOS userspace can be a single Go binary (or a small set of binaries) dropped into a buildroot rootfs overlay. No package manager, no runtime dependencies, no shared libraries. (HIGH confidence)

**What about Rust's performance advantage?** The 10-30% raw performance difference is irrelevant here. The bottleneck is LLM API latency (100ms-2s per call), not CPU throughput. The agent runtime is I/O-bound, not compute-bound. Local embedding via ONNX is the only compute-heavy operation, and Go can call it via CGO or use a subprocess.

## Recommended Stack

### Layer 0: Buildroot / Kernel

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| Buildroot | 2025.02+ | Minimal Linux build system | Standard tool for custom embedded Linux. `qemu_x86_64_defconfig` gets a bootable system in minutes. | HIGH |
| Linux Kernel | 6.x (buildroot default) | Hardware abstraction | Buildroot bundles a matching kernel. Don't override unless needed. | HIGH |
| BusyBox | (buildroot default) | Minimal userspace utilities | Provides sh, mount, etc. in ~2MB. Needed for early boot before Go binary takes over. | HIGH |
| QEMU | 9.x / latest | Development and demo VM | Target platform per project requirements. Use `-enable-kvm` for near-native speed on Linux hosts. | HIGH |

**Buildroot Configuration Strategy:**
- Start with `make qemu_x86_64_defconfig`
- Enable `BR2_ROOTFS_OVERLAY` to inject Go binaries into the rootfs
- Set `BR2_INIT_NONE` or use BusyBox init with a custom `/etc/init.d/` script that launches the Go agent binary
- Keep kernel minimal: networking, virtio drivers, FUSE module, that's it
- Target: ext2 rootfs image + bzImage kernel

### Layer 1: Agent Runtime (Core)

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| Go | 1.23+ | Primary language | Static binaries, goroutine concurrency, fast compilation, official Anthropic SDK. See decision rationale above. | HIGH |
| anthropic-sdk-go | latest GA | Claude API integration | Official Anthropic SDK. GA status, type-safe, streaming support, retries, error handling. | HIGH |
| NATS (embedded) | 2.10+ | Inter-agent message bus | Embeddable Go server. Pub/sub + request/reply + JetStream persistence. No external daemon. Sub-millisecond latency. | HIGH |
| hanwen/go-fuse v2 | 2.8.0 | FUSE filesystem | Most actively maintained Go FUSE library. Full protocol support up to 7.12.28. | HIGH |

### Layer 2: Semantic Data

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| Qdrant | 1.13+ (server) | Vector database | Written in Rust, production-grade. Run as a separate process in the OS. Best-in-class for semantic search with payload filtering. | HIGH |
| fastembed (via subprocess or FFI) | See note | Local embedding generation | ONNX-based, no GPU needed. Supports all-MiniLM-L6-v2 for 384-dim embeddings. See integration note below. | MEDIUM |
| chromem-go | 0.x (beta) | Embedded vector search fallback | Pure Go, zero dependencies, in-memory with persistence. Good for development; swap to Qdrant for production scale. | MEDIUM |
| SQLite (via go-sqlite3 or modernc.org/sqlite) | 3.45+ | Structured metadata storage | Entity metadata, relationships, temporal data, agent state. Pure Go driver available (modernc.org/sqlite -- no CGO needed). | HIGH |
| BLAKE3 (via zeebo/blake3) | latest | Content-addressed hashing | Fast, parallelizable, SIMD-accelerated. Content-addressed storage needs reliable, fast hashing. Pure Go implementation available. | HIGH |

**Embedding Integration Note:** fastembed-rs is the most mature local embedding library, but it's Rust-native. For Go, there are two pragmatic approaches:
1. **Preferred:** Run Qdrant server (which includes FastEmbed) as a separate process. Qdrant handles both storage AND embedding generation.
2. **Alternative:** Use chromem-go with OpenAI-compatible embedding API calls (to a local model server or Claude's embedding endpoint when available).
3. **Fallback:** Call a small Rust/Python embedding binary as a subprocess.

### Layer 3: Integration

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| net/http (stdlib) | Go stdlib | HTTP client for APIs | No external dependency needed. Go's stdlib HTTP client is production-grade. | HIGH |
| os/exec (stdlib) | Go stdlib | CLI tool execution | Spawning git, curl, etc. Built into Go. | HIGH |
| encoding/json (stdlib) | Go stdlib | JSON marshaling | API request/response handling. Built into Go. | HIGH |

### Layer 4: Human Interface

| Technology | Version | Purpose | Why | Confidence |
|------------|---------|---------|-----|------------|
| Bubble Tea v2 | 2.0.0 | Terminal UI framework | Elm Architecture (Model-Update-View). Charmbracelet ecosystem is the gold standard for Go TUIs. v2 ships a new renderer based on ncurses algorithm. | HIGH |
| Bubbles | latest | TUI component library | Pre-built components (text input, viewport, list, spinner, table) for Bubble Tea. | HIGH |
| Lip Gloss | latest | Terminal styling | CSS-like styling for terminal output. Same Charmbracelet ecosystem. | HIGH |

### Supporting Libraries

| Library | Version | Purpose | When to Use | Confidence |
|---------|---------|---------|-------------|------------|
| zerolog | latest | Structured logging | All daemon logging. JSON output, zero-allocation. | HIGH |
| cobra | latest | CLI framework | If exposing admin CLI commands alongside the conversational shell. | HIGH |
| go-sqlite3 (modernc) | latest | Pure Go SQLite | Metadata storage without CGO. Enables `CGO_ENABLED=0` builds. | HIGH |
| nats.go | latest | NATS Go client | Agent-to-agent messaging. Pairs with embedded NATS server. | HIGH |
| fsnotify | latest | Filesystem event watching | Watching for changes from FUSE mount or external tools. | MEDIUM |
| go-humanize | latest | Human-readable formatting | Byte sizes, time durations, etc. for the conversational UI. | LOW |

### Development Tools

| Tool | Version | Purpose | Why | Confidence |
|------|---------|---------|-----|------------|
| Go toolchain | 1.23+ | Compilation | Fast compile times (~seconds). Built-in testing, formatting, vetting. | HIGH |
| Air | latest | Hot reload | `air` watches Go files and rebuilds on change. Essential for rapid iteration. | MEDIUM |
| golangci-lint | latest | Linting | Comprehensive linter aggregator. Catches bugs before runtime. | HIGH |
| delve | latest | Debugger | Go debugger. Works with VS Code. | MEDIUM |

## Alternatives Considered

| Category | Recommended | Alternative | Why Not |
|----------|-------------|-------------|---------|
| **Language** | Go | Rust | Rust has 30% better raw perf but adds weeks of development time. This is a hackathon. LLM API latency dominates, not CPU cycles. No official Anthropic SDK for Rust. |
| **Language** | Go | Python | Python lacks static binaries, has GIL issues with concurrency, and is too slow for an OS runtime layer. Fine for scripting agents but not the core daemon. |
| **Vector DB** | Qdrant (separate process) | Milvus, Weaviate, Pinecone | Qdrant is Rust-native (fast, small footprint), has excellent filtering, and can run as a lightweight local server. Milvus is heavy. Weaviate brings its own Go runtime. Pinecone is cloud-only. |
| **Vector DB** | Qdrant | sqlite-vec | sqlite-vec is simpler but lacks advanced filtering, payload storage, and the query capabilities Qdrant provides. Good for prototyping only. |
| **Message Bus** | NATS (embedded) | Redis, RabbitMQ, ZeroMQ | NATS embeds into Go processes. Redis/RabbitMQ are separate heavy services. ZeroMQ requires CGO. NATS also provides persistence via JetStream. |
| **Message Bus** | NATS | Tokio channels (if Rust) | Channels are intra-process only. NATS provides inter-process pub/sub which is needed for the multi-agent architecture. |
| **TUI** | Bubble Tea v2 | Ratatui (Rust) | Bubble Tea is the Go equivalent. Both are excellent. Decision follows from language choice. |
| **FUSE** | hanwen/go-fuse v2 | bazil/fuse, fuser (Rust) | hanwen/go-fuse is more actively maintained than bazil. v2 API is cleaner. |
| **Metadata DB** | SQLite (pure Go driver) | PostgreSQL, sled, redb | SQLite needs no server, has zero-config, and the pure Go driver eliminates CGO. Perfect for embedded OS. |
| **Hashing** | BLAKE3 | SHA-256 | BLAKE3 is faster (especially with SIMD), parallelizable, and designed for content addressing. No security downside vs SHA-256 for this use case. |
| **Init** | BusyBox init + Go binary | systemd, custom Rust init | Systemd is massive overkill. BusyBox init is ~50KB, just launches the Go binary. Keep it simple. |

## What NOT to Use

| Technology | Why Not |
|------------|---------|
| **systemd** | Enormous for an embedded OS. BusyBox init + a single Go binary is the right pattern. Systemd brings hundreds of dependencies. |
| **Docker/containers** | You ARE the OS. There is no host to containerize on. |
| **Electron/web UI** | No browser in this OS. Terminal is the interface. Bubble Tea handles it. |
| **gRPC for internal comms** | Over-engineered for inter-agent messaging. NATS pub/sub is simpler, faster, and embeddable. Use gRPC only if talking to external services that require it (like Qdrant client). |
| **Python for core runtime** | No static binaries. GIL kills concurrency. Startup time too slow for PID 1 replacement. Fine for agent scripts but not the daemon. |
| **Kubernetes** | This is a single-machine OS, not a cluster orchestrator. |
| **MongoDB** | Heavy, requires a server daemon, not embeddable. SQLite + Qdrant covers all data needs. |
| **Kafka** | Massive. NATS is the right-sized message bus for an embedded OS. |
| **CGO dependencies** | Break `CGO_ENABLED=0` static builds. Avoid any library that requires CGO. Use pure Go alternatives (modernc.org/sqlite over mattn/go-sqlite3, zeebo/blake3 over C blake3 bindings). |

## Stack Patterns by Variant

### Hackathon Demo (MVP)

```
Buildroot (qemu_x86_64_defconfig)
  + BusyBox init
  + Single Go binary (agent runtime + embedded NATS + conversational shell)
  + SQLite for metadata
  + chromem-go for vector search (embedded, no separate process)
  + Claude API via anthropic-sdk-go
  + Bubble Tea v2 for TUI
```

Everything in one binary. Simplest deployment. Boot to shell in seconds.

### Production Architecture

```
Buildroot (custom defconfig)
  + BusyBox init -> launches supervisor
  + Go binary: agent-runtime (with embedded NATS)
  + Go binary: semantic-shell (Bubble Tea UI)
  + Qdrant server: vector storage + FastEmbed
  + FUSE mount: semantic filesystem bridge
  + SQLite: metadata, agent state, audit log
  + Claude API via anthropic-sdk-go
```

Separate processes for reliability. Qdrant handles serious vector workloads.

### Development Environment

```
Host OS (Windows/Mac/Linux)
  + Go toolchain
  + Air (hot reload)
  + QEMU for testing full boot
  + Qdrant Docker container for development
  + SQLite for local testing
```

Develop on host, test in QEMU. Fast iteration cycle.

## Installation

```bash
# Go toolchain (download from go.dev)
# Ensure Go 1.23+ is installed

# Initialize module
go mod init github.com/your-org/agentos

# Core dependencies
go get github.com/anthropics/anthropic-sdk-go
go get github.com/nats-io/nats-server/v2
go get github.com/nats-io/nats.go
go get github.com/hanwen/go-fuse/v2
go get github.com/charmbracelet/bubbletea/v2
go get github.com/charmbracelet/bubbles
go get github.com/charmbracelet/lipgloss
go get modernc.org/sqlite
go get github.com/zeebo/blake3
go get github.com/rs/zerolog
go get github.com/philippgille/chromem-go

# Qdrant (run separately for production vector search)
# Download from https://github.com/qdrant/qdrant/releases
# Or: docker run -p 6333:6333 -p 6334:6334 qdrant/qdrant

# Qdrant Go client (when using external Qdrant)
go get github.com/qdrant/go-client

# Development tools
go install github.com/air-verse/air@latest
go install github.com/golangci/golangci-lint/cmd/golangci-lint@latest

# Buildroot (clone for OS image building)
# git clone https://gitlab.com/buildroot.org/buildroot.git
# cd buildroot && make qemu_x86_64_defconfig && make menuconfig
```

### Build Commands

```bash
# Build static binary for Linux (from any OS)
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o agentos ./cmd/agentos

# Build for host (development)
go build -o agentos ./cmd/agentos

# Run tests
go test ./...

# Lint
golangci-lint run

# Boot in QEMU (after buildroot image is built)
qemu-system-x86_64 \
  -kernel output/images/bzImage \
  -hda output/images/rootfs.ext2 \
  -append "root=/dev/sda rw console=ttyS0" \
  -enable-kvm \
  -nographic \
  -m 2G
```

## Version Compatibility Matrix

| Component | Min Version | Tested Version | Notes |
|-----------|-------------|----------------|-------|
| Go | 1.23 | 1.23+ | Need generics, structured logging |
| Buildroot | 2025.02 | 2025.02+ | x86_64 QEMU defconfig included |
| QEMU | 8.0 | 9.x | KVM acceleration recommended |
| Qdrant | 1.13 | 1.13+ | For production vector search |
| NATS Server | 2.10 | 2.10+ | JetStream included |
| Bubble Tea | 2.0.0 | 2.0.0 | Major rewrite with new renderer |
| SQLite | 3.45 | 3.45+ | Via modernc.org/sqlite (pure Go) |
| Linux Kernel | 6.1 | 6.x | FUSE support required |

## Sources

### Official Documentation
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html)
- [Anthropic Client SDKs](https://platform.claude.com/docs/en/api/client-sdks)
- [Anthropic Go SDK](https://platform.claude.com/docs/en/api/sdks/go)
- [anthropic-sdk-go on GitHub](https://github.com/anthropics/anthropic-sdk-go)
- [NATS.io](https://nats.io/)
- [Qdrant Documentation](https://qdrant.tech/documentation/fastembed/)
- [Tokio (Rust async runtime)](https://tokio.rs/)
- [Ratatui (Rust TUI)](https://ratatui.rs/)
- [Bubble Tea v2 Release](https://github.com/charmbracelet/bubbletea/releases/tag/v2.0.0)
- [hanwen/go-fuse](https://github.com/hanwen/go-fuse)
- [fuser (Rust FUSE)](https://github.com/cberner/fuser)
- [BLAKE3 Official](https://github.com/BLAKE3-team/BLAKE3)
- [fastembed-rs on crates.io](https://crates.io/crates/fastembed)
- [qdrant-client Rust on crates.io](https://crates.io/crates/qdrant-client)
- [chromem-go on GitHub](https://github.com/philippgille/chromem-go)

### Comparison and Analysis
- [Rust vs Go 2025 - JetBrains](https://blog.jetbrains.com/rust/2025/06/12/rust-vs-go/)
- [Rust vs Go - Bitfield Consulting](https://bitfieldconsulting.com/posts/rust-vs-go)
- [Go vs Python vs Rust 2025](https://pullflow.com/blog/go-vs-python-vs-rust-complete-performance-comparison/)
- [Rust vs Go 2026: 7 Tests](https://tech-insider.org/rust-vs-go-2026/)
- [Building Static Go Binaries](https://eli.thegreenplace.net/2024/building-static-binaries-with-go-on-linux/)
- [Build a Linux Kernel Running Only a Go Binary](https://remy.io/blog/custom-built-kernel-running-go-binary/)

### Tutorials and Guides
- [QEMU + Buildroot Guide](https://petermalmgren.com/qemu-buildroot/)
- [Minimal Buildroot QEMU Systems](https://gist.github.com/chrisdone/02e165a0004be33734ac2334f215380e)
- [Creating Custom Filesystem with Rust and FUSE](https://codezup.com/creating-a-custom-file-system-with-rust-and-fuse/)
- [FastEmbed ONNX Lightweight Inference](https://johal.in/fastembed-onnx-lightweight-embedding-inference-2025/)
- [Qdrant + FastEmbed with Rust](https://redandgreen.co.uk/qdrant-fastembed-with-rust/rust-programming/)
