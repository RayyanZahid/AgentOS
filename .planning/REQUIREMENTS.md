# Requirements: AgentOS

**Defined:** 2026-03-24
**Core Value:** The computer works for you -- an AI agent orchestrates everything through direct programmatic access, eliminating the need for GUIs, file managers, and manual app-switching.

## v1 Requirements

Requirements for v0.1 hackathon demo. Each maps to roadmap phases.

### Boot & System Foundation

- [ ] **BOOT-01**: System boots in QEMU from buildroot Linux image with custom minimal kernel (virtio only)
- [ ] **BOOT-02**: BusyBox init runs as PID 1 and supervises the agent runtime binary with auto-restart on crash
- [ ] **BOOT-03**: Agent runtime is a single static Go binary (CGO_ENABLED=0) injected via rootfs overlay
- [ ] **BOOT-04**: System boots to conversational shell in under 60 seconds with KVM acceleration
- [ ] **BOOT-05**: Linux boot process is invisible to user -- no login prompt, no kernel messages (quiet boot)
- [ ] **BOOT-06**: KVM/WHPX hardware acceleration is verified and working on development machine
- [ ] **BOOT-07**: ccache is enabled in buildroot configuration for fast rebuilds

### Agent Runtime

- [ ] **AGNT-01**: Agent scheduler manages goroutine-based agents with priority levels (CRITICAL/HIGH/NORMAL/LOW)
- [ ] **AGNT-02**: Agent lifecycle management supports states: REGISTERED, STARTING, RUNNING, SUSPENDED, STOPPED
- [ ] **AGNT-03**: At least 5 domain agents run concurrently (briefing, email, calendar, health, finance)
- [ ] **AGNT-04**: User can see running agents and their states via a "ps" equivalent command
- [ ] **AGNT-05**: Agent spawning and completion is visible in the UI in real-time
- [ ] **AGNT-06**: Each agent runs with a cancelable context.Context for clean shutdown

### LLM Integration & Cost Control

- [ ] **LLM-01**: LLM gateway abstracts Claude API access -- all agents call gateway, none call provider directly
- [ ] **LLM-02**: Claude API integration via official anthropic-sdk-go with streaming support
- [ ] **LLM-03**: Per-agent token budget enforced at the gateway level
- [ ] **LLM-04**: Circuit breaker per agent: 3 failures in 2 minutes opens circuit with exponential backoff
- [ ] **LLM-05**: Global system-wide token budget per minute prevents runaway cost
- [ ] **LLM-06**: 5-turn maximum per agent-to-agent conversation to prevent recursive loops
- [ ] **LLM-07**: Pre-generated fallback responses available when API is unavailable or times out

### Message Bus

- [ ] **NATS-01**: NATS server embedded in the Go binary -- no external daemon
- [ ] **NATS-02**: All inter-agent communication uses NATS pub/sub topics
- [ ] **NATS-03**: TUI connects to NATS for bidirectional user-agent messaging
- [ ] **NATS-04**: Message bus provides full audit trail of agent-to-agent communication

### Semantic Data Layer

- [ ] **DATA-01**: SQLite metadata store with content-addressed blob storage (BLAKE3 hash as primary key)
- [ ] **DATA-02**: FTS5 full-text search enabled for natural language queries over stored data
- [ ] **DATA-03**: chromem-go vector index wrapped behind a VectorStore interface for semantic similarity search
- [ ] **DATA-04**: Pre-computed demo dataset loaded from disk at boot: synthetic emails, calendar events, health metrics, finance transactions
- [ ] **DATA-05**: Pre-baked embedding vectors bundled in rootfs -- no live embedding generation at boot
- [ ] **DATA-06**: Temporal awareness -- data queries can reference relative time ("last Tuesday", "this week")
- [ ] **DATA-07**: Entity extraction indexes people, dates, amounts, and project references from stored data

### Integration Layer (Mock)

- [ ] **INTG-01**: Mock email provider implements EmailProvider interface with synthetic inbox data
- [ ] **INTG-02**: Mock calendar provider implements CalendarProvider interface with synthetic events
- [ ] **INTG-03**: Mock health provider implements HealthProvider interface with synthetic vitals (heart rate, sleep, steps)
- [ ] **INTG-04**: Mock finance provider implements FinanceProvider interface with synthetic transactions
- [ ] **INTG-05**: All mock providers use the same interface that real providers would implement
- [ ] **INTG-06**: Mock data is realistic enough to demonstrate meaningful agent reasoning

### Conversational Shell & UI

- [ ] **SHEL-01**: Bubble Tea v2 terminal UI renders as primary and only interface
- [ ] **SHEL-02**: User can type natural language and receive structured agent responses
- [ ] **SHEL-03**: LLM responses stream token-by-token to the TUI (not delivered as a block)
- [ ] **SHEL-04**: Static welcome message renders immediately on boot before any LLM call
- [ ] **SHEL-05**: Progressive loading indicators shown during agent/LLM operations
- [ ] **SHEL-06**: Agent status bar visible showing active agents and their states
- [ ] **SHEL-07**: At least 5 natural language commands work reliably via keyword-based intent routing

### Morning Briefing

- [ ] **BREF-01**: Morning briefing agent executes automatically on boot without user prompting
- [ ] **BREF-02**: Briefing aggregates data from all domain agents (email, calendar, health, finance)
- [ ] **BREF-03**: Meta-agent queries domain agents in parallel and handles partial failures gracefully
- [ ] **BREF-04**: Briefing is synthesized via Claude API into a coherent personalized summary
- [ ] **BREF-05**: Briefing streams to TUI progressively -- user sees content building in real-time

### Meta-Agent & Intent Routing

- [ ] **META-01**: Meta-agent classifies user intent and routes to appropriate domain agent
- [ ] **META-02**: Keyword-based intent routing covers all scripted demo interactions reliably
- [ ] **META-03**: Unknown intents are handled gracefully -- meta-agent responds conversationally rather than failing
- [ ] **META-04**: Meta-agent can query multiple domain agents to compose cross-domain answers

### Tiered Autonomy

- [ ] **AUTO-01**: Four autonomy tiers implemented: routine (silent), moderate (notification), sensitive (approval required), dangerous (hard block)
- [ ] **AUTO-02**: Each agent action is classified into an autonomy tier before execution
- [ ] **AUTO-03**: Routine actions execute silently with log entry only
- [ ] **AUTO-04**: Moderate actions show notification in TUI without blocking
- [ ] **AUTO-05**: Sensitive actions prompt user for approval before proceeding
- [ ] **AUTO-06**: Dangerous actions are hard-blocked with explanation of why
- [ ] **AUTO-07**: All four tiers are demonstrable within a single 60-second demo flow

### Inter-Agent Communication

- [ ] **COMM-01**: Agents can send structured messages to other agents via NATS topics
- [ ] **COMM-02**: Inter-agent message log is visible in the TUI -- user can see agents collaborating
- [ ] **COMM-03**: At least one demo scenario shows two agents collaborating (e.g., calendar conflict triggers email reschedule)

### Error Handling & Resilience

- [ ] **ERR-01**: No Python tracebacks, Go panics, or raw error messages shown to user -- all errors are human-readable
- [ ] **ERR-02**: Individual agent failures are contained -- one agent crashing does not affect others
- [ ] **ERR-03**: Integration failures produce friendly messages ("I couldn't reach your email provider")
- [ ] **ERR-04**: System continues functioning with reduced capability when integrations fail
- [ ] **ERR-05**: BusyBox init auto-restarts the agent binary if it crashes

### Demo Hardening

- [ ] **DEMO-01**: Complete 60-second demo script runs end-to-end reliably
- [ ] **DEMO-02**: Pre-recorded backup demo video exists as fallback
- [ ] **DEMO-03**: Cached LLM responses available for scripted demo flow -- demo works even if Claude API is down
- [ ] **DEMO-04**: Boot time measured and verified under 60 seconds on actual demo hardware

## v2 Requirements

Deferred to future releases. Tracked but not in current roadmap.

### Real Integrations

- **RINTG-01**: Real email integration via IMAP/SMTP with OAuth
- **RINTG-02**: Real calendar integration via CalDAV/Google Calendar API
- **RINTG-03**: Real health wearable integration (Fitbit/Oura/Whoop APIs)
- **RINTG-04**: Real financial integration via Plaid API for bank transactions
- **RINTG-05**: Real Git/GitHub integration via CLI and API
- **RINTG-06**: Real smart home integration via HomeAssistant/MQTT

### Advanced Features

- **ADV-01**: FUSE filesystem bridge for traditional program compatibility
- **ADV-02**: Persistent semantic storage across reboots
- **ADV-03**: End-of-day summary agent
- **ADV-04**: Focus/interrupt/dashboard mode switching
- **ADV-05**: Capability-based permission denial demonstration
- **ADV-06**: Live agent spawning from natural language
- **ADV-07**: Cost/budget tracking dashboard in status bar
- **ADV-08**: Project engine with GSD lifecycle per project
- **ADV-09**: Prescription tracking and health intervention automation
- **ADV-10**: Continuous tax preparation and financial reporting

### Platform

- **PLAT-01**: Multi-user support with authentication and session isolation
- **PLAT-02**: Real hardware boot (Raspberry Pi, x86-64 UEFI)
- **PLAT-03**: Plugin/extension system for third-party agents
- **PLAT-04**: Distributed multi-node agent execution
- **PLAT-05**: Cloud sync (opt-in, encrypted)

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| Voice/speech interface | Massive complexity (ASR/TTS/latency), marginal demo value -- text is faster for demos |
| GUI/graphical desktop | No desktop IS the paradigm shift -- terminal OS is the thesis |
| Browser automation / computer use | Explicitly prohibited -- all integration via APIs/CLIs only |
| Real API integrations for v0.1 | OAuth flows, rate limits, edge cases would consume all dev time -- mock proves architecture |
| Plugin marketplace | Building discoverability/trust/install is a product, not a feature -- v0.3+ |
| Multi-user support | Authentication, isolation, sessions -- irrelevant for single-user hackathon demo |
| Persistent cross-reboot storage | Full durability is major engineering -- in-memory with pre-loaded data sufficient for demo |
| Distributed agent execution | Multi-node networking/consensus/state-sync -- single QEMU VM is the target |
| systemd as init | Hundreds of dependencies, 5-15s overhead -- BusyBox init is sufficient |
| CGO-dependent libraries | Breaks static binary deployment to minimal rootfs |
| Local LLM inference | QEMU CPU/memory constraints make this impractical -- use Claude API |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| BOOT-01 | Phase 1 | Pending |
| BOOT-02 | Phase 1 | Pending |
| BOOT-03 | Phase 1 | Pending |
| BOOT-04 | Phase 1 | Pending |
| BOOT-05 | Phase 1 | Pending |
| BOOT-06 | Phase 1 | Pending |
| BOOT-07 | Phase 1 | Pending |
| AGNT-01 | Phase 2 | Pending |
| AGNT-02 | Phase 2 | Pending |
| AGNT-03 | Phase 7 | Pending |
| AGNT-04 | Phase 2 | Pending |
| AGNT-05 | Phase 2 | Pending |
| AGNT-06 | Phase 2 | Pending |
| LLM-01 | Phase 3 | Pending |
| LLM-02 | Phase 3 | Pending |
| LLM-03 | Phase 3 | Pending |
| LLM-04 | Phase 3 | Pending |
| LLM-05 | Phase 3 | Pending |
| LLM-06 | Phase 3 | Pending |
| LLM-07 | Phase 10 | Pending |
| NATS-01 | Phase 3 | Pending |
| NATS-02 | Phase 3 | Pending |
| NATS-03 | Phase 3 | Pending |
| NATS-04 | Phase 3 | Pending |
| DATA-01 | Phase 5 | Pending |
| DATA-02 | Phase 5 | Pending |
| DATA-03 | Phase 5 | Pending |
| DATA-04 | Phase 5 | Pending |
| DATA-05 | Phase 5 | Pending |
| DATA-06 | Phase 5 | Pending |
| DATA-07 | Phase 5 | Pending |
| INTG-01 | Phase 6 | Pending |
| INTG-02 | Phase 6 | Pending |
| INTG-03 | Phase 6 | Pending |
| INTG-04 | Phase 6 | Pending |
| INTG-05 | Phase 6 | Pending |
| INTG-06 | Phase 6 | Pending |
| SHEL-01 | Phase 4 | Pending |
| SHEL-02 | Phase 4 | Pending |
| SHEL-03 | Phase 4 | Pending |
| SHEL-04 | Phase 4 | Pending |
| SHEL-05 | Phase 4 | Pending |
| SHEL-06 | Phase 4 | Pending |
| SHEL-07 | Phase 7 | Pending |
| BREF-01 | Phase 7 | Pending |
| BREF-02 | Phase 7 | Pending |
| BREF-03 | Phase 7 | Pending |
| BREF-04 | Phase 7 | Pending |
| BREF-05 | Phase 7 | Pending |
| META-01 | Phase 7 | Pending |
| META-02 | Phase 7 | Pending |
| META-03 | Phase 7 | Pending |
| META-04 | Phase 7 | Pending |
| AUTO-01 | Phase 8 | Pending |
| AUTO-02 | Phase 8 | Pending |
| AUTO-03 | Phase 8 | Pending |
| AUTO-04 | Phase 8 | Pending |
| AUTO-05 | Phase 8 | Pending |
| AUTO-06 | Phase 8 | Pending |
| AUTO-07 | Phase 8 | Pending |
| COMM-01 | Phase 9 | Pending |
| COMM-02 | Phase 9 | Pending |
| COMM-03 | Phase 9 | Pending |
| ERR-01 | Phase 10 | Pending |
| ERR-02 | Phase 10 | Pending |
| ERR-03 | Phase 7 | Pending |
| ERR-04 | Phase 7 | Pending |
| ERR-05 | Phase 10 | Pending |
| DEMO-01 | Phase 10 | Pending |
| DEMO-02 | Phase 10 | Pending |
| DEMO-03 | Phase 10 | Pending |
| DEMO-04 | Phase 10 | Pending |

**Coverage:**
- v1 requirements: 72 total
- Mapped to phases: 72
- Unmapped: 0

---
*Requirements defined: 2026-03-24*
*Last updated: 2026-03-24 after roadmap creation (10-phase fine-grained structure)*
