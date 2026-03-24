# Project Research Summary

**Project:** AgentOS
**Domain:** AI-native operating system (QEMU-bootable hackathon demo)
**Researched:** 2026-03-24
**Confidence:** MEDIUM-HIGH

---

## Executive Summary

AgentOS is an AI-native operating system where agents are the primary abstraction instead of processes, a semantic data layer replaces the hierarchical filesystem, and a conversational shell replaces the desktop GUI. The system boots inside a QEMU VM via a minimal buildroot Linux image and must deliver a "boot-to-morning-briefing" experience in under 60 seconds. Research across all four dimensions converges on a clear approach: a single Go static binary running as a supervised process under BusyBox init, embedding NATS for inter-agent messaging, using SQLite plus chromem-go for the semantic store, and Bubble Tea v2 for the terminal UI. The official Anthropic Go SDK provides the LLM integration layer. This stack produces a single deployable binary with no runtime dependencies, cross-compiles from any host OS, and avoids CGO complexity that would break static builds.

The recommended product strategy is demo-first, vertical-slice development. The critical demo path is: QEMU boots in under 5 seconds with KVM, the agent runtime starts in under 500ms, a static welcome renders immediately, mock integrations initialize in under 2 seconds, and the morning briefing streams to the user from the Claude API within 30 seconds of boot. P0 features are: boot-to-conversational-shell, agent runtime with visible lifecycle, morning briefing, natural language command execution, mock integration layer (email, calendar, one more), and graceful error handling. The highest-leverage P1 differentiators are tiered autonomy (routine/notify/approve/block) and visible inter-agent communication -- both demonstrate the paradigm shift from traditional OS to agent OS with minimal additional implementation effort.

The dominant risks are all well-documented and preventable. Buildroot configuration mistakes cause 45-minute rebuild cycles; the mitigation is locking the defconfig in Phase 1 and enabling ccache. Runaway agent loops can generate thousands of dollars of API charges in minutes; hard per-agent token budgets and turn limits must be implemented before multi-agent communication is enabled. Scope creep is the most likely demo-killer: the architecture describes 8 layers and 15+ features, but the demo only requires 4 layers and 6 features to be compelling. The team must hit a working end-to-end demo at the 50% time mark and treat everything after that as polish.

---

## Key Findings

### Recommended Stack

**Primary language: Go 1.23+** (not Rust, not Python). Rationale: static binary deployment via `CGO_ENABLED=0` cross-compilation, official Anthropic SDK (`anthropic-sdk-go`, GA status), first-class goroutine concurrency for multi-agent runtime, NATS server embeddable directly in the Go process, and hackathon-speed productivity versus Rust's weeks of learning curve. The 10-30% raw performance difference versus Rust is irrelevant: the bottleneck is LLM API latency (100ms-2s per call), not CPU throughput.

| Layer | Technology | Version | Rationale |
|-------|-----------|---------|-----------|
| OS Build | Buildroot | 2025.02+ | Standard embedded Linux; `qemu_x86_64_defconfig` boots in minutes |
| Hardware | QEMU | 9.x | Target platform; use `-enable-kvm` for near-native speed |
| Init | BusyBox init | default | ~50KB, boots <1s, handles PID 1 zombie reaping so Go binary does not have to |
| Agent Runtime | Go | 1.23+ | Static binary, goroutines, official Anthropic SDK |
| LLM Integration | anthropic-sdk-go | latest GA | Official, type-safe, streaming support, retries, error handling built-in |
| Message Bus | NATS (embedded) | 2.10+ | Embeds into Go process; no external daemon; sub-ms pub/sub + JetStream |
| Metadata Storage | SQLite (modernc.org/sqlite) | 3.45+ | Pure Go driver (no CGO), single file, zero config, FTS5 built-in |
| Vector Search (MVP) | chromem-go | 0.x | Pure Go, in-memory, zero dependencies; wrap behind interface for swappability |
| Vector Search (production) | Qdrant | 1.13+ | Separate process, Rust-native, production-grade filtering and FastEmbed |
| Content Hashing | zeebo/blake3 | latest | Pure Go, fast, SIMD-accelerated, designed for content addressing |
| FUSE | hanwen/go-fuse v2 | 2.8.0 | Actively maintained; defer to post-MVP (no demo scenario requires it) |
| Terminal UI | Bubble Tea v2 | 2.0.0 | Elm Architecture; Charmbracelet gold standard for Go TUI |
| Logging | zerolog | latest | Zero-allocation structured JSON logging |

**Critical version note:** Bubble Tea v2 is a major rewrite from v1 (new module path `charm.land/bubbletea/v2`, new renderer). Use v2 from the start; do not build on v1 and migrate. If v2 proves unstable during the hackathon, v1 is a working fallback.

**What NOT to use:** systemd (hundreds of dependencies, 5-15s overhead), Docker/containers (you ARE the OS), gRPC for inter-agent comms (over-engineered; NATS is simpler and embeddable), any CGO-dependent library (breaks static builds), Python for core runtime (no static binaries, GIL kills concurrency).

---

### Expected Features

**Must Ship -- P0 (demo is broken without these):**

| Feature | Why Required | Notes |
|---------|-------------|-------|
| Boot-to-conversational-shell | The defining first impression; Linux must be invisible | Buildroot + BusyBox init; agent shell appears, not a Linux login prompt |
| Agent runtime with lifecycle management | Core innovation claim; must show spawn/run/complete/fail | At least 3 visible agents: briefing, email, calendar |
| Morning briefing | "Wow moment" that proves proactive OS, not reactive chatbot | Mock data explicitly OK; aggregates calendar, email, health, finance |
| Natural language command execution | Without this, it is a chatbot, not an OS | Minimum 5 commands that work; keyword routing adequate for MVP |
| Mock integration layer | Proves integration architecture; real APIs are out of scope | Email, calendar, one more; must use same interface as real providers |
| Graceful error handling | Any traceback or crash breaks the OS illusion | Circuit breakers per agent; human-readable failure messages |

**Should Ship -- P1 (demo is good without, great with):**

| Feature | "Wow per LOC" | Notes |
|---------|--------------|-------|
| Tiered autonomy (routine/notify/approve/block) | Highest | Show all 4 tiers in the 60-second demo; visible per-action classification |
| Inter-agent communication visibility | High | Show agents collaborating; most platforms hide this; this is the OS differentiator |
| Semantic data query ("what did I work on last Tuesday?") | High | Requires semantic store with pre-loaded data and pre-computed embeddings |
| Live agent spawning from conversation | Medium | User creates an agent; it appears in the status display |
| Cost/budget tracking display | Medium | Tokens used, estimated cost, budget remaining per agent in the status bar |

**Nice to Have -- P2 (polish, not substance):**
- Focus/interrupt mode switching (quick to implement, demonstrates attention management)
- End-of-day summary (bookend to morning briefing)
- Agent status dashboard (rich TUI showing all agent states)
- Capability permission demonstration (show agent being denied access to data outside its domain)

**Explicitly Deferred -- Never for v0.1:**
- Voice/speech interface (massive complexity, marginal demo value)
- Real API integrations (OAuth, rate limits, edge cases consume all available dev time)
- GUI/graphical desktop (no desktop IS the paradigm shift; this is a terminal OS)
- Browser automation / computer use (explicitly prohibited per PROJECT.md)
- Plugin/extension marketplace (product, not feature; v0.3+)
- Multi-user support (irrelevant for single-user hackathon demo; v0.3+)
- Persistent cross-reboot storage (in-memory with pre-loaded data is sufficient)
- Distributed/multi-node agent execution (single QEMU VM is the target)

---

### Architecture Approach

**Core pattern: Single Go binary, goroutine-per-agent, embedded NATS, event-driven.**

The entire AgentOS userspace compiles to one static Go binary. BusyBox init (PID 1) supervises it with `::respawn:` for automatic restart on crash. Agents are goroutines (2-4KB each vs ~30MB per process), sharing the in-process semantic store and NATS bus. The TUI is another goroutine in the same process, connected to the NATS bus. For the hackathon, "single binary" is non-negotiable -- it is the difference between a demo that works reliably and one that requires setup.

**8-layer architecture (build bottom-up):**

| Layer | Components | MVP Status |
|-------|-----------|-----------|
| 0: Hardware Abstraction | Buildroot, BusyBox init, Linux kernel (virtio only), QEMU | Required |
| 1: Agent Runtime | Agent scheduler, lifecycle manager, embedded NATS, LLM gateway, budget enforcer, circuit breakers | Required |
| 2: Semantic Data | SQLite + chromem-go, BLAKE3 content addressing, FTS5 full-text search | Required |
| 3: Integration Layer | Mock adapters (email, calendar, health, finance) with standard interfaces | Required |
| 4: Project Engine | GSD lifecycle, multi-project orchestration | Nice to have |
| 5: Life Management | Health, finance, time engines | Thin mock implementations |
| 6: Human Interface | Bubble Tea v2 conversational shell, dashboard/focus/interrupt modes | Required |
| 7: Meta-Agent | Intent routing, morning briefing aggregation, cross-domain planning | Required |

**Key architectural decisions (all supported by research):**

1. **BusyBox init is PID 1, not the agent binary.** PID 1 must handle zombie reaping (`waitpid`) and signal forwarding. Application code does not implement these correctly. If the Go binary is PID 1 and crashes, the kernel panics. BusyBox init provides free crash recovery via `::respawn:`.

2. **Goroutines over processes.** Agent-as-goroutine is 7,500x more memory-efficient (2KB vs 30MB) and spawns in microseconds. All agents share direct in-process access to the semantic store and NATS client. Processes are used only for truly isolated operations (e.g., running untrusted code).

3. **NATS embedded in the binary.** The agent runtime IS the message bus. No external daemon, no IPC overhead. All inter-agent and TUI-to-agent communication is NATS pub/sub. This creates a full audit trail and enables loose coupling -- the TUI is just another subscriber.

4. **Pre-computed embeddings for hackathon.** Generating embeddings live at boot adds latency and dependencies. Pre-compute demo data embeddings at build time. The semantic store loads pre-baked vectors on boot in under 2 seconds.

5. **FUSE is optional for MVP.** No demo scenario requires traditional filesystem compatibility. Build it only if time remains after the demo works end-to-end.

6. **LLM gateway abstracts the backend.** All agents call the gateway; none call providers directly. Budget is enforced at the gateway; no agent can bypass it. Backend priority: Claude API (primary) -> cached responses (demo fallback). Keyword-based intent routing in the meta-agent replaces LLM-based classification for hackathon speed and reliability.

**Data flow (user request path):**
```
User types in Bubble Tea TUI
  -> Publishes to NATS "user.input"
  -> Meta-agent classifies intent (keyword matching)
  -> Routes to domain agent via NATS "agent.{domain}.request"
  -> Domain agent queries semantic store for context
  -> Domain agent calls LLM gateway (budget check -> scheduler -> Claude API)
  -> Streams response to NATS "response.{trace_id}"
  -> TUI subscribes and renders streaming text
```

**Boot time budget (target: <60 seconds with KVM):**

| Phase | Target | Notes |
|-------|--------|-------|
| QEMU + kernel | 2-5s | With KVM. Without KVM: 15-30s (high risk for demo) |
| BusyBox init | <1s | Minimal rcS: mount filesystems only |
| Go binary start | <500ms | Static binary, no runtime initialization |
| NATS + SQLite + data load | <2s | In-process, pre-computed data loaded from disk |
| TUI immediate welcome | <500ms | Renders before any LLM call |
| LLM briefing generation | 5-30s | Dominant cost; Cloud API: 3-8s; Local CPU: 15-30s |
| Total | ~10-40s | Well within 60s budget with buffer |

---

### Critical Pitfalls

**Pitfall 1: Buildroot configuration hell (CRITICAL -- Phase 1)**
Any kernel config change can trigger a 30-60 minute full rebuild without warning. Buildroot does not detect which packages need rebuilding when configuration changes. Prevention: lock the defconfig in Phase 1 before writing any agent code. Enable ccache (`BR2_CCACHE=y`). Build a "golden" buildroot image that includes everything needed upfront (FUSE support, virtio drivers, networking). The Go binary is injected via `BR2_ROOTFS_OVERLAY` without triggering any buildroot package rebuilds -- this is the key advantage of the Go static binary approach.

**Pitfall 2: Agent-as-PID-1 crash kills the OS (CRITICAL -- Phase 1)**
If the Go binary runs as PID 1 and crashes, the kernel panics and the system requires a hard reboot. PID 1 has mandatory kernel responsibilities (zombie reaping via `waitpid`, signal forwarding) that application code does not implement. Prevention: BusyBox init is PID 1 always. The agent binary runs as a supervised `::respawn:` child process. Implement `signal.Notify(sigChan, syscall.SIGTERM, syscall.SIGINT)` in Go and ensure all spawned subprocesses are waited on via `cmd.Wait()`.

**Pitfall 3: Runaway agent loop generates catastrophic API costs (CRITICAL -- Phase 2)**
Two agents in a recursive conversation loop generated a $47,000 API bill in 11 days (documented real-world case). Multi-agent error amplification reaches 17x in poorly coordinated systems. Prevention (non-negotiable, must exist before multi-agent communication is enabled): hard per-agent token budgets enforced at the LLM gateway, 5-turn maximum per agent-to-agent conversation, circuit breakers (3 failures in 2 minutes = circuit open, exponential backoff), global system-wide token budget per minute, and a provider-level spend cap set on the API key itself as the ultimate backstop.

**Pitfall 4: "Impressive architecture, zero working demo" -- scope death (CRITICAL -- all phases)**
The architecture spans 8 layers and 15+ features. Building scaffolding for all of them will consume the entire hackathon. The demo requires only 4 layers and 6 features to be compelling. Prevention: define the exact 3-minute demo script before writing any code. Every line of code must serve that script. The "demo works end-to-end" milestone must be hit at 50% of available hackathon time. Build one complete vertical slice (boot -> agent starts -> morning briefing renders -> user asks question -> agent responds with real data) before building any second feature. Pre-record a backup demo video as soon as the first working version exists.

**Pitfall 5: Boot time exceeds 60-second target (CRITICAL -- Phase 1)**
Default buildroot/kernel configs include drivers for nonexistent QEMU hardware, filesystem checks, delay loop calibration, and console output that pushes boot time to 90+ seconds. Prevention: strip the kernel to virtio only (network, block, ext4, FUSE), add `quiet lpj=<value>` to boot parameters (skip console output and calibration), use BusyBox init not systemd (systemd adds 5-15s), use `-enable-kvm` in QEMU. Measure every boot during development; any regression above 30 seconds requires immediate investigation.

**Pitfall 6: CGO dependency breaks static binary (CRITICAL -- Phase 1)**
Using `mattn/go-sqlite3` or any C-binding library breaks `CGO_ENABLED=0` builds. The binary produces a cryptic "No such file or directory" error at runtime in the minimal buildroot rootfs (this is the dynamic linker error, not a file error). Prevention: use `modernc.org/sqlite` (pure Go, no CGO), `zeebo/blake3` (pure Go), `chromem-go` (pure Go). Test every new dependency with `CGO_ENABLED=0 go build` before committing to it. Run `file <binary>` to verify "statically linked" in the output.

**Pitfall 7: Blank screen during LLM call breaks demo (HIGH -- Phase 2)**
If nothing appears on screen for 10-30 seconds while the LLM generates the initial briefing, judges assume the system is broken. Prevention: print a static welcome message as the very first Bubble Tea render action, before any LLM call begins. Show progressive loading ("Connecting to services... Checking email... Building briefing..."). Stream LLM responses token-by-token using the Anthropic SDK's streaming API. Have a pre-generated fallback briefing if the API call fails or times out.

**Pitfall 8: QEMU without KVM is 10-50x slower (HIGH -- Phase 1)**
Without KVM hardware acceleration, QEMU runs in full software emulation. Boot time goes from 5 seconds to 60+ seconds and runtime performance becomes unusable. Prevention: use `-enable-kvm` on Linux hosts. On Windows, use WSL2 with nested virtualization enabled or `-accel whpx` (Windows Hypervisor Platform). Test on the actual demo machine at least 24 hours before the demo. If no hardware acceleration is available, the live QEMU boot demo may need to be replaced with a pre-recorded video.

---

## Implications for Roadmap

### Suggested Phase Structure

The dependency graph and demo-first principle produce a natural 6-phase build order. Each phase delivers a demonstrable vertical slice and validates a critical architectural assumption before building on top of it.

**Phase 1: Foundation (Boot + Static Binary)**
- Buildroot configured for QEMU x86_64 with minimal kernel (virtio block, virtio network, ext4, FUSE, tty -- nothing else)
- BusyBox init with `::respawn:` entry in `/etc/inittab` supervising the Go binary
- Static Go binary (`CGO_ENABLED=0 GOOS=linux GOARCH=amd64`) that boots and prints to terminal
- Config system (environment variables or TOML file) for API keys and endpoints -- no hardcoded values
- KVM acceleration verified and working on development machine and the actual demo machine
- `CGO_ENABLED=0` build verified; `file <binary>` confirms "statically linked"
- ccache enabled in buildroot to reduce future rebuild times
- Deliverable: QEMU boots in under 10 seconds; Go binary runs; text appears on screen
- Validates: Build pipeline, cross-compilation, rootfs overlay injection
- Pitfalls addressed: #1 (buildroot config hell), #2 (PID 1 design), #5 (boot time), #6 (static binary), #8 (KVM)

**Phase 2: Agent Runtime + Message Bus + TUI**
- Embedded NATS server initialized inside the Go binary on startup
- Agent goroutine lifecycle (REGISTERED -> STARTING -> RUNNING -> SUSPENDED -> STOPPED)
- Agent scheduler with priority queue (CRITICAL > HIGH > NORMAL > LOW) and round-robin within priority
- LLM gateway with Claude API backend via `anthropic-sdk-go`, streaming enabled
- Per-agent budget enforcer: token budget, API call limit per hour, turn limit (5 max per agent-to-agent conversation), circuit breaker
- Goroutine cancellation via `context.Context` throughout -- no goroutine starts without a cancelable context
- Bubble Tea v2 TUI showing static welcome, connected to NATS for bidirectional messaging
- Deliverable: Boot -> TUI appears -> user types -> NATS round-trip -> response echoes back; basic LLM query works with budget tracking visible
- Validates: Message bus, agent lifecycle, TUI rendering, LLM integration, cost tracking
- Pitfalls addressed: #3 (runaway loops), goroutine leaks, Bubble Tea v2 version decision, blank screen (#7)

**Phase 3: Semantic Data Layer + Mock Integrations**
- SQLite semantic store with content-addressed blob storage (BLAKE3 hash as primary key), objects table, entities table, temporal table, FTS5 virtual table for full-text search
- chromem-go vector index wrapped behind a `VectorStore` interface (so it can be swapped for Qdrant without changing agent code)
- Pre-computed demo dataset loaded from disk at boot: synthetic emails, calendar events, health metrics, finance transactions, with pre-baked embedding vectors
- Mock integration adapters (MockEmailProvider, MockCalendarProvider, MockHealthProvider, MockFinanceProvider) implementing the same standard interfaces that real providers would use
- Deliverable: "What did I work on last Tuesday?" answered from semantic store; mock data visible through integration adapter queries
- Validates: Data layer correctness, integration interface pattern, semantic search with pre-computed embeddings
- Pitfalls addressed: chromem-go beta instability (interface abstraction), over-engineering vector search (FTS5 first), FUSE deferred

**Phase 4: Domain Agents + Morning Briefing (DEMO MILESTONE -- 50% checkpoint)**
- Meta-agent with keyword-based intent routing to domain agents
- Email agent, calendar agent, health agent, finance agent -- each using mock providers, each with narrow system prompt and limited tool access
- Morning briefing: meta-agent queries all domain agents in parallel, aggregates results, calls Claude API once for briefing synthesis, streams output to TUI
- Agent status display visible in TUI status bar ("ps" equivalent: agent name, state, tokens used)
- Deliverable: Boot -> morning briefing streams to screen within 60 seconds, aggregating from all mock data sources; user can ask follow-up questions; agents respond correctly
- Validates: Multi-agent orchestration, morning briefing end-to-end, full P0 demo path
- **This is the 50% time checkpoint. If the demo does not work end-to-end at this phase, cut scope immediately rather than continue building.**

**Phase 5: Autonomy + Differentiators**
- Tiered autonomy system (Routine/Moderate/Sensitive/Dangerous) with interrupt mode overlay rendered in Bubble Tea when approval is required
- Inter-agent communication with visible message log in TUI (show agents collaborating in real-time)
- Live agent spawning from natural language ("start monitoring my deployment" -> new agent appears in status)
- Cost tracking dashboard (tokens used, estimated cost in USD, budget remaining per agent) in status bar
- Focus/interrupt mode switching via natural language ("focus mode", "interrupt me for urgent only")
- Deliverable: Complete 60-second demo script runs; all P0 and P1 features demonstrated end-to-end
- Validates: Autonomy tiers, inter-agent collaboration, dynamic agent creation, attention management

**Phase 6: Polish + Demo Hardening**
- Pre-record backup demo video; this is not optional -- it is risk management
- Cache all LLM responses for the scripted demo flow so the demo works even if the Claude API is down
- End-of-day summary (bookend to morning briefing)
- Capability permission demonstration (show email agent being denied access to finance data)
- Graceful degradation: verify each integration failure is contained; system continues with reduced capability message
- Performance pass: measure boot time, verify <60s, investigate any regression
- Deliverable: Demo is bulletproof; all critical failure modes have documented recovery paths

---

### Phase Ordering Rationale

1. **Phase 1 before everything else.** Without a bootable QEMU image and a working static binary, no other work can be integrated or tested. Buildroot configuration mistakes discovered in Phase 3 waste days. CGO issues discovered in Phase 4 require rewrites. Both must be caught in Phase 1.

2. **Phase 2 before adding intelligence.** The budget enforcer and circuit breakers must exist before multi-agent communication is enabled. This is not optional -- it is the difference between a controlled experiment and a $47K API bill. The TUI must also exist before any LLM integration to avoid blank screen issues.

3. **Phase 3 before building agents.** Mock integrations must implement the correct interfaces from day one. Building agents before the integration interface is defined causes rework. Pre-computing embeddings is a build-time task that must be done before Phase 4's morning briefing can aggregate data.

4. **Phase 4 is the 50% checkpoint.** The morning briefing is the integration test of everything below it. If it does not work by the halfway point, there is no path to a complete demo. This is where scope must be cut if necessary.

5. **Phase 5 for differentiators.** Tiered autonomy and inter-agent visibility have lower technical risk than the P0 stack. They come after the foundation is proven, not before. Building autonomy before agents exist is premature.

6. **Phase 6 for resilience, last.** You cannot harden what does not work. Demo hardening and backup video recording are only meaningful once the demo runs end-to-end.

---

### Research Flags

**Phases with well-documented patterns (standard implementation, no deep research needed):**
- Phase 1 (Buildroot/QEMU): Official manual is comprehensive; `qemu_x86_64_defconfig` is a known-good baseline; multiple community tutorials exist. Execute the documented patterns.
- Phase 2 (NATS embedded, Bubble Tea v2): Official documentation is comprehensive. NATS embedding pattern is documented with Go code examples. Execute.
- Phase 3 (SQLite schema, chromem-go basic usage): Libraries are well-documented for basic operations. The schema design is straightforward. Execute.

**Phases that may benefit from a research spike before implementation:**
- Phase 2 (Claude API streaming into Bubble Tea TUI): The specific pattern of streaming tokens from `anthropic-sdk-go` into a Bubble Tea `viewport.Model` via NATS is a novel integration. A 2-4 hour spike to prototype this integration is recommended before committing to Phase 2 architecture.
- Phase 4 (Parallel agent aggregation for morning briefing): How to query 4-5 domain agents concurrently, handle partial failures (one agent times out), and aggregate results into a coherent briefing has nuance. Reference the AIOS scheduling paper and consider a design spike.
- Phase 5 (Interrupt mode UX in Bubble Tea): Making the approval overlay feel natural without blocking the main conversation requires TUI design thought. Study AG-UI interrupt patterns and the Anthropic autonomy measurement framework before implementing.

---

## Confidence Assessment

| Area | Confidence | Basis |
|------|-----------|-------|
| Stack (Go, NATS, SQLite, Bubble Tea) | HIGH | Multiple independent sources, official documentation, verified library compatibility, Go static binary approach is well-proven for embedded Linux |
| Buildroot + QEMU setup | HIGH | Official documentation is comprehensive; `qemu_x86_64_defconfig` is a known-good baseline; multiple implementation guides verified |
| Agent runtime architecture (goroutine-per-agent) | MEDIUM-HIGH | AIOS research (ICLR/COLM 2025) provides academic validation; goroutine-per-agent is idiomatic Go; novel composition for OS context but patterns are sound |
| Semantic data layer (SQLite + chromem-go) | MEDIUM | chromem-go is beta software; SQLite FTS5 is well-proven; the overall approach is pragmatic but not validated against demo-scale workloads |
| Bubble Tea v2 | MEDIUM | v2 released late 2025/early 2026; official documentation exists but community examples are sparse; v1 fallback is low-risk and well-understood |
| Morning briefing UX and timing | MEDIUM | Google CC and similar products validate the concept; specific implementation timing (LLM latency variance) requires hands-on measurement |
| Tiered autonomy implementation | MEDIUM-HIGH | Anthropic research validates the framework conceptually; Go/Bubble Tea implementation is straightforward; the UX flow needs iteration |
| Boot time target (<60s with KVM) | HIGH (achievable) | With KVM: kernel 2-5s + binary 500ms + data load 2s + LLM 5-30s = well within budget. Without KVM on Windows: requires WSL2 nested virtualization or WHPX -- must verify on demo machine |
| Overall | MEDIUM-HIGH | The architecture is internally consistent, the stack choices are validated, and the pitfalls are well-understood. The primary risk is execution speed (scope creep, demo polish), not unknown technical blockers. |

---

## Gaps to Address

1. **Demo machine KVM support.** The 60-second boot target is achievable with KVM but risky without it. The team must verify that the actual demo laptop supports KVM (Linux) or WHPX (Windows with Hyper-V) before Phase 1 ends. If hardware acceleration is unavailable, the live QEMU boot demo must be replaced with a pre-recorded video or the demo must run on a Linux machine that supports KVM.

2. **Bubble Tea v2 streaming integration.** Token-by-token streaming from `anthropic-sdk-go` into a Bubble Tea `viewport.Model` via a NATS subscription is a novel integration pattern. This should be a 2-4 hour Phase 2 spike to validate before committing to the architecture. The key question: can NATS message callbacks safely trigger Bubble Tea `Cmd` messages without race conditions?

3. **Dedicated API key with spend limit.** A dedicated Claude API key with a hard provider-level spend cap must be provisioned before Phase 2 begins. Do not start any multi-agent testing without this backstop in place. This is the ultimate defense against the runaway loop scenario.

4. **Embedding strategy for demo data.** Pre-computing embeddings at build time is the right call, but the embedding model and output format must be decided before Phase 3 begins. Recommended approach: run Qdrant with FastEmbed in a Docker container during development, batch-embed all demo data, serialize the vectors to a file, and bundle that file in the buildroot rootfs overlay. Commit the pre-computed embeddings to the repository.

5. **chromem-go interface abstraction.** Before writing any agent code that touches the vector store, wrap chromem-go behind a `VectorStore` interface with `Add(doc)`, `Query(text, n, filters)`, and `Delete(id)` methods. This must be done at the start of Phase 3, not after. If chromem-go proves unreliable, the fallback is a simple in-memory map with cosine similarity -- trivial to swap if the interface is defined.

6. **Intent routing coverage for the demo script.** The keyword-based intent router in the meta-agent must handle every user utterance in the scripted 60-second demo. Map the full demo script to keywords before Phase 4 implementation begins. Unknown intents during the demo are recoverable (meta-agent handles general chat); no agent responding to a scripted question is not.

7. **FUSE kernel config.** If the FUSE bridge is attempted in Phase 6, the buildroot kernel must have `CONFIG_FUSE_FS=y`. Add this to the golden buildroot config in Phase 1 proactively. Discovering this missing in Phase 6 triggers a full buildroot rebuild.

---

## Sources

Sources are aggregated from the four research files. Confidence levels are as assessed in each individual file.

### Official Documentation
- [Anthropic Go SDK (GitHub)](https://github.com/anthropics/anthropic-sdk-go) -- official, GA
- [Anthropic Client SDKs](https://platform.claude.com/docs/en/api/client-sdks) -- official
- [NATS Embedded Server](https://docs.nats.io/running-a-nats-service/configuration/embedding) -- official
- [NATS.io](https://nats.io/) -- official
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html) -- official
- [Bubble Tea v2 Release](https://github.com/charmbracelet/bubbletea/releases/tag/v2.0.0) -- official
- [hanwen/go-fuse v2](https://github.com/hanwen/go-fuse) -- official
- [chromem-go](https://github.com/philippgille/chromem-go) -- official (beta)
- [modernc.org/sqlite](https://pkg.go.dev/modernc.org/sqlite) -- official
- [Qdrant Documentation](https://qdrant.tech/documentation/) -- official
- [OWASP AI Agent Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/AI_Agent_Security_Cheat_Sheet.html) -- official
- [AG-UI: Agent-User Interaction Protocol](https://docs.ag-ui.com/introduction) -- official

### Academic Research
- [AIOS: LLM Agent Operating System (COLM 2025)](https://arxiv.org/abs/2403.16971) -- HIGH confidence, peer-reviewed
- [AIOS Semantic Filesystem LSFS (ICLR 2025)](https://proceedings.iclr.cc/paper_files/paper/2025/file/517eb19e99947f60afff0cf93e451825-Paper-Conference.pdf) -- HIGH confidence, peer-reviewed
- [Anthropic: Measuring AI Agent Autonomy](https://www.anthropic.com/research/measuring-agent-autonomy) -- HIGH confidence, primary source
- [Why Multi-Agent LLM Systems Fail (arXiv)](https://arxiv.org/html/2503.13657v1) -- HIGH confidence, 14 failure modes documented
- [FUSE Performance Analysis (USENIX FAST 2017)](https://www.usenix.org/system/files/conference/fast17/fast17-vangoor.pdf) -- HIGH confidence

### Real-World Case Studies
- [17x Error Trap in Multi-Agent Systems](https://towardsdatascience.com/why-your-multi-agent-system-is-failing-escaping-the-17x-error-trap-of-the-bag-of-agents/) -- HIGH confidence
- [$47K Runaway Agent Loop](https://techstartups.com/2025/11/14/ai-agents-horror-stories-how-a-47000-failure-exposed-the-hype-and-hidden-risks-of-multi-agent-systems/) -- MEDIUM confidence, single case but widely cited
- [90% of AI Agent Projects Fail (patterns analysis)](https://dev.to/nebulagg/why-90-of-ai-agent-projects-fail-and-the-patterns-that-fix-it-1dma) -- MEDIUM confidence

### Boot and Embedded Linux
- [Building Static Binaries with Go on Linux](https://eli.thegreenplace.net/2024/building-static-binaries-with-go-on-linux/) -- HIGH confidence
- [Build a Linux Kernel Running Only a Go Binary](https://remy.io/blog/custom-built-kernel-running-go-binary/) -- HIGH confidence
- [Bootlin Boot Time Optimization Training](https://bootlin.com/doc/training/boot-time/boot-time-slides.pdf) -- HIGH confidence
- [QEMU + Buildroot Guide](https://petermalmgren.com/qemu-buildroot/) -- MEDIUM confidence

### Language Comparison
- [Rust vs Go 2026: 7 Tests](https://tech-insider.org/rust-vs-go-2026/) -- MEDIUM confidence
- [Go vs Python vs Rust 2025](https://pullflow.com/blog/go-vs-python-vs-rust-complete-performance-comparison/) -- MEDIUM confidence
