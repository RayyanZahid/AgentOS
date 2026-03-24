# Architecture Patterns

**Domain:** AI-Native Operating System (Agent OS)
**Researched:** 2026-03-24
**Overall Confidence:** MEDIUM-HIGH

This document defines the architecture for AgentOS: an AI-native operating system where agents are the primary abstraction (not processes), semantic data replaces the hierarchical filesystem, and a conversational shell replaces the desktop GUI. The system boots in QEMU via a buildroot Linux image and must achieve boot-to-briefing in under 60 seconds.

---

## Recommended Architecture

### System Overview

```
+------------------------------------------------------------------+
|                    Layer 7: META-AGENT                            |
|  Cross-domain reasoning, resource allocation, strategic planning |
+------------------------------------------------------------------+
|                    Layer 6: HUMAN INTERFACE                       |
|  Conversational shell (Bubble Tea TUI), dashboard/focus/interrupt|
+------------------------------------------------------------------+
|  Layer 4: PROJECT ENGINE  |  Layer 5: LIFE MANAGEMENT            |
|  GSD lifecycle, multi-    |  Health, finance, time, relationship |
|  project orchestration    |  engines with tiered autonomy        |
+--------------------------+---------------------------------------+
|                    Layer 3: INTEGRATION LAYER                     |
|  API adapters, CLI wrappers, mock providers, capability system   |
+------------------------------------------------------------------+
|                    Layer 2: SEMANTIC DATA LAYER                   |
|  Content-addressed store, SQLite + vector search, FUSE bridge,   |
|  entity extraction, temporal awareness, embedding pipeline       |
+------------------------------------------------------------------+
|                    Layer 1: AGENT RUNTIME                         |
|  Agent scheduler, lifecycle manager, message bus (NATS embedded),|
|  context manager, budget enforcer, circuit breakers              |
+------------------------------------------------------------------+
|                    Layer 0: HARDWARE ABSTRACTION                  |
|  Buildroot Linux, BusyBox init, kernel + drivers, networking     |
+------------------------------------------------------------------+
|                    HARDWARE / QEMU                                |
+------------------------------------------------------------------+
```

### Component Boundaries

| Component | Responsibility | Communicates With | Implementation |
|-----------|---------------|-------------------|----------------|
| **BusyBox init** | Boot sequence, mount filesystems, start agent runtime | Agent Runtime (spawns it) | Shell script (inittab + rcS) |
| **Agent Runtime Daemon** (`agentos`) | Agent lifecycle, scheduling, embedded NATS bus, budget enforcement | All layers above; init below | Go static binary |
| **Agent Scheduler** | Priority queue, round-robin LLM access, goroutine management | Agent Runtime (subcomponent) | Go (goroutines + channels) |
| **Message Bus** (NATS embedded) | Pub/sub and req/rep between agents and layers | All agents, all layers | Go (embedded nats-server) |
| **LLM Gateway** | Route to local inference or cloud API, budget gating | All agents via scheduler | Go (HTTP client to llama-server or Claude API) |
| **Semantic Store** | Content-addressed blob storage, metadata, vector search | FUSE bridge, all agents via API | Go + SQLite (modernc.org/sqlite) |
| **FUSE Bridge** | Virtual filesystem exposing semantic store to traditional tools | Semantic Store, Linux VFS | Go (hanwen/go-fuse v2) |
| **Integration Adapters** | Normalize external APIs into agent-consumable tools | Integration Layer, agents | Go (net/http, os/exec) |
| **Project Engine** | GSD lifecycle management per project | Agent Runtime, Semantic Store | Go (domain agent) |
| **Life Engines** | Domain-specific reasoning (health, finance, time) | Meta-Agent, Integration Layer | Go (domain agents) |
| **Conversational Shell** (`agentsh`) | TUI rendering, user input, streaming output | Agent Runtime via NATS | Go (Bubble Tea v2) |
| **Meta-Agent** | Cross-domain planning, resource allocation, world model | All domain agents, Agent Runtime | Go (orchestrator agent) |

### Key Architectural Decision: Single Binary (Hackathon) vs. Multi-Binary (Production)

**Hackathon:** Everything compiles into a single Go binary: agent runtime, embedded NATS server, Bubble Tea TUI, semantic store, FUSE bridge, all agents. One binary dropped into buildroot rootfs overlay. Boot to shell in seconds.

**Production:** Separate binaries for runtime, shell, and FUSE bridge. Qdrant replaces chromem-go for vector search. Same architecture, different deployment topology.

This document describes patterns that apply to both. Code examples assume the single-binary hackathon approach.

---

## Data Flow

### Boot Sequence (Target: <60 seconds)

```
QEMU powers on
    |
    v
Linux kernel boots (buildroot, ~2-5s with KVM)
    |
    v
BusyBox init runs /etc/init.d/rcS
    |-- Mount /proc, /sys, /dev, /tmp
    |-- Mount data partition (if persistent storage enabled)
    |-- Exec /usr/bin/agentos (the single Go binary)
    |
    v
agentos initializes (single process, concurrent goroutines):
    |-- Start embedded NATS server (in-process, <100ms)
    |-- Open SQLite databases (semantic store, agent state)
    |-- Initialize vector search index (chromem-go, in-memory)
    |-- Load pre-computed demo data (embeddings, mock integrations)
    |-- Spawn agent goroutines: meta-agent, project-agent, life-agents
    |-- Start Bubble Tea TUI on stdout/stdin
    |-- Display immediate static welcome: "AgentOS starting..."
    |-- Signal "system_ready" on NATS
    |
    v
Meta-Agent goroutine receives "system_ready":
    |-- Queries semantic store for user context
    |-- Queries integration adapters (mock: email, calendar, health, finance)
    |-- Calls LLM gateway for briefing generation
    |   (Claude API via anthropic-sdk-go, or local llama-server)
    |-- Publishes briefing to NATS topic "response.briefing"
    |
    v
Bubble Tea TUI receives briefing via NATS subscription:
    |-- Streams Markdown into conversation viewport
    |-- User sees briefing, cursor ready for input
```

**Boot Time Budget:**

| Phase | Target | Notes |
|-------|--------|-------|
| QEMU + kernel | 2-5s | With KVM. Without KVM: 15-30s (may blow budget) |
| BusyBox init | <1s | Minimal rcS: mount filesystems only |
| Go binary start | <500ms | Static binary, no runtime initialization |
| NATS + SQLite + data load | <2s | In-process, pre-computed data |
| Agent spawning | <500ms | Goroutines are ~2KB each, instant |
| TUI render | <500ms | Immediate static welcome |
| LLM briefing generation | 5-30s | **Dominant cost.** Cloud API: 3-8s. Local CPU: 15-30s |
| **Total** | **~10-40s** | Within 60s budget. Buffer for variance. |

### Request Flow (User Asks a Question)

```
User types in Bubble Tea TUI
    |
    v
TUI publishes to NATS: subject "user.input"
    payload: {text: "...", mode: "dashboard|focus", trace_id: "uuid"}
    |
    v
Meta-Agent subscribes to "user.input", receives message:
    |-- Classify intent (can use simple keyword matching for hackathon,
    |   or LLM-based classification for sophistication)
    |-- Route to appropriate domain agent via NATS:
    |   "agent.email.request", "agent.project.request", etc.
    |
    v
Domain Agent (e.g., email-agent):
    |-- Queries semantic store for relevant context
    |-- Calls integration adapter if needed (mock email provider)
    |-- Requests LLM inference via agent scheduler:
    |   scheduler checks budget -> queues request -> calls LLM gateway
    |-- Receives LLM response
    |-- Stores relevant results in semantic store
    |-- Publishes response to NATS: "response.{trace_id}"
    |
    v
TUI subscribes to "response.*", receives response:
    |-- Streams text into conversation viewport
    |-- Updates status bar (agent name, tokens used, mode)
```

### Data Ingestion Flow

```
External data arrives (mock email, calendar event, health metric)
    |
    v
Integration Adapter normalizes to standard DataObject:
    {
        Content:     []byte,
        ContentType: "text/plain",
        Source:      "email",
        Timestamp:   time.Now(),
        Metadata:    map[string]any{"from": "...", "subject": "..."},
    }
    |
    v
Semantic Store ingestion pipeline:
    |-- Hash content (BLAKE3) for content-addressing
    |-- Check for duplicate (hash exists? skip)
    |-- Store blob in content-addressed table
    |-- Generate embedding:
    |   Option A: Pre-computed (hackathon, fastest)
    |   Option B: Local via llama-server /v1/embeddings
    |   Option C: Cloud embedding API
    |-- Extract entities (people, dates, projects, topics)
    |   (For hackathon: tag-based, not LLM extraction)
    |-- Store metadata + embedding + entity links in SQLite
    |-- Publish "data.ingested" event on NATS
    |
    v
FUSE bridge receives "data.ingested", refreshes virtual directory cache
```

---

## Component Deep Dives

### Layer 0: Hardware Abstraction (Buildroot Linux)

**Init System: BusyBox init (not systemd, not s6)**

Use BusyBox init because it ships with buildroot by default, has zero additional dependencies, boots in under a second, and is simple enough to reason about for a hackathon. systemd adds 5-15 seconds of service management overhead and pulls in hundreds of dependencies. s6 is elegant but adds unnecessary complexity.

The `/etc/inittab` configuration:

```
::sysinit:/etc/init.d/rcS
::respawn:/usr/bin/agentos
::shutdown:/etc/init.d/rcK
```

**Critical design decision:** `agentos` is NOT PID 1. BusyBox init remains PID 1 because:
1. PID 1 must handle zombie reaping (`waitpid` on orphaned children). Application code rarely does this correctly.
2. PID 1 must handle signal forwarding. The kernel does not deliver SIGTERM to PID 1 unless it registers a handler.
3. If PID 1 crashes, the kernel panics. BusyBox init is battle-tested; our Go binary is not.
4. `::respawn:` means init auto-restarts `agentos` on crash. Free supervision.

**Buildroot Configuration Essentials:**
- Start: `make qemu_x86_64_defconfig`
- Kernel: stripped to essentials (virtio block + net, ext4, FUSE, tty, networking)
- Remove: USB, sound, GPU, Bluetooth, WiFi, all real hardware drivers
- Root filesystem: ext2 or initramfs (cpio for fastest boot)
- Init: BusyBox init (default, do not change)
- Overlay: `BR2_ROOTFS_OVERLAY` points to directory containing `/usr/bin/agentos` binary and `/models/` directory
- Boot params: `quiet lpj=<value>` to suppress console output and skip calibration
- QEMU: `-enable-kvm -m 2G -smp 2 -nographic`

### Layer 1: Agent Runtime

**Architecture: Single-process, goroutine-per-agent with shared memory**

The agent runtime is a single Go binary that manages all agents as goroutines. This is the most consequential architectural choice. The alternatives (process-per-agent, container-per-agent) are rejected because:

1. **Memory:** Each Go goroutine uses ~2-4KB of stack. A Python/Node process uses ~30MB. With 10 agents, that is 40KB vs. 300MB.
2. **Communication:** Goroutines communicate via Go channels (zero-copy, in-process). Separate processes require serialization over IPC.
3. **Boot time:** Spawning 10 goroutines takes microseconds. Spawning 10 processes takes seconds.
4. **Shared state:** All agents share the same SQLite connection, NATS client, and LLM gateway. No duplication.

```go
// Conceptual structure of the agent runtime
type Runtime struct {
    bus       *nats.Conn          // Embedded NATS server + client
    store     *SemanticStore      // SQLite + chromem-go
    scheduler *AgentScheduler     // Priority queue for LLM access
    budget    *BudgetEnforcer     // Per-agent token/call tracking
    registry  *AgentRegistry      // Known agents + capabilities
    agents    map[string]*Agent   // Running agent instances
}

func (r *Runtime) Start(ctx context.Context) error {
    // 1. Start embedded NATS
    r.bus = startEmbeddedNATS()

    // 2. Open semantic store
    r.store = openSemanticStore("/data/semantic.db")

    // 3. Spawn core agents as goroutines
    for _, config := range r.registry.CoreAgents() {
        agent := NewAgent(config, r)
        go agent.Run(ctx)  // Each agent is a goroutine
        r.agents[config.Name] = agent
    }

    // 4. Signal readiness
    r.bus.Publish("system.ready", nil)
    return nil
}
```

**Agent Scheduler Design:**

Inspired by AIOS (Rutgers, COLM 2025), the scheduler manages contention for the shared LLM resource. Whether using a local llama-server (single-threaded) or a cloud API (rate-limited), agents must queue for access.

```
Scheduling Policy: Priority + Round-Robin hybrid
- Priority levels: CRITICAL (user-facing) > HIGH (active task) > NORMAL (background) > LOW (prefetch)
- Within same priority: Round-robin via Go channel select to prevent starvation
- Budget check before every LLM call: reject if agent over budget
- Circuit breaker: if agent fails 3x in a row, pause for exponential backoff
- Turn limit: no agent-to-agent conversation exceeds 5 turns without human review
```

```go
type AgentScheduler struct {
    queues   [4]chan LLMRequest  // CRITICAL, HIGH, NORMAL, LOW
    gateway  LLMGateway
    budget   *BudgetEnforcer
}

func (s *AgentScheduler) Submit(req LLMRequest) (LLMResponse, error) {
    // Check budget
    if !s.budget.CanSpend(req.AgentID, req.EstimatedTokens) {
        return LLMResponse{}, ErrBudgetExceeded
    }

    // Check circuit breaker
    if s.breakers[req.AgentID].IsOpen() {
        return LLMResponse{}, ErrCircuitOpen
    }

    // Queue by priority
    s.queues[req.Priority] <- req

    // Process from highest priority first
    resp, err := s.gateway.Call(req)
    if err != nil {
        s.breakers[req.AgentID].RecordFailure()
        return resp, err
    }

    s.budget.Deduct(req.AgentID, resp.TokensUsed)
    return resp, nil
}
```

**Agent Lifecycle:**

```
REGISTERED -> STARTING -> RUNNING -> (SUSPENDED | ERROR | STOPPED)
                                         |
                                    RUNNING (resumed)
```

Each agent declares capabilities at registration:

```go
type AgentConfig struct {
    Name         string            `toml:"name"`
    Capabilities []string          `toml:"capabilities"`
    Budget       BudgetConfig      `toml:"budget"`
    Priority     Priority          `toml:"priority"`
    Autonomy     AutonomyTier      `toml:"autonomy"`
}

// Example
// [agent.email]
// name = "email-agent"
// capabilities = ["store.read", "store.write", "integration.email"]
// priority = "normal"
// autonomy = "moderate"
// [agent.email.budget]
// tokens_per_hour = 50000
// api_calls_per_hour = 100
```

### Message Bus: NATS (Embedded)

**Why NATS over alternatives:**

| Option | Verdict | Reason |
|--------|---------|--------|
| D-Bus | Rejected | Heavy, complex, being replaced by varlink in systemd |
| ZeroMQ | Rejected | Requires CGO bindings; breaks static binary goal |
| NNG/pynng | Rejected | No Go bindings without CGO; Python-centric |
| Raw Unix sockets | Rejected | Too low-level; would need to build framing, pub/sub, patterns |
| MQTT | Rejected | Requires external broker process (mosquitto, NanoMQ) |
| **NATS (embedded)** | **Selected** | Embeddable in Go process (no separate daemon), sub-ms latency, pub/sub + request/reply + JetStream persistence, pure Go (no CGO), 10+ years production proven |

**The killer feature:** NATS server can be embedded directly into the Go binary. No external daemon, no IPC overhead, no process coordination. The agent runtime IS the message bus.

```go
import (
    natsserver "github.com/nats-io/nats-server/v2/server"
    nats "github.com/nats-io/nats.go"
)

func startEmbeddedNATS() *nats.Conn {
    opts := &natsserver.Options{
        Host: "127.0.0.1",
        Port: 4222,       // Or use in-process client for zero-network
        NoLog: true,
        NoSigs: true,
    }
    server, _ := natsserver.NewServer(opts)
    go server.Start()
    server.ReadyForConnections(5 * time.Second)

    conn, _ := nats.Connect(nats.DefaultURL)
    return conn
}
```

**Subject (Topic) Hierarchy:**

```
system.ready           - Runtime initialization complete
system.shutdown        - Graceful shutdown signal
user.input             - User typed something in the TUI
user.mode              - User changed mode (dashboard/focus/interrupt)
agent.{name}.request   - Directed request to a specific agent
agent.{name}.status    - Agent status change (running, suspended, error)
response.{trace_id}    - Response to a specific user request
data.ingested          - New data added to semantic store
data.query             - Semantic search request
budget.alert           - Agent approaching budget limit
budget.exceeded        - Agent exceeded budget (paused)
autonomy.approve       - Request for user approval (sensitive action)
autonomy.deny          - User denied a sensitive action
```

**Message Format (JSON over NATS):**

```json
{
    "id": "uuid-v4",
    "type": "user_input | agent_response | system_event | data_event",
    "source": "agent_name",
    "target": "agent_name | broadcast",
    "timestamp": "2026-03-24T09:15:00Z",
    "trace_id": "uuid-v4 for request correlation",
    "payload": {
        "text": "...",
        "data": {}
    }
}
```

### Layer 2: Semantic Data Layer

**Architecture: SQLite (pure Go) + chromem-go (hackathon) / Qdrant (production)**

**Hackathon approach:** Everything in-process. SQLite for structured metadata via `modernc.org/sqlite` (pure Go, no CGO). chromem-go for vector search (pure Go, in-memory with optional persistence). BLAKE3 for content-addressing via `zeebo/blake3` (pure Go).

**Production approach:** Replace chromem-go with Qdrant server (separate process, Rust-native, production-grade vector search with filtering).

**Content-Addressed Storage Design:**

```sql
-- semantic.db (single file for hackathon simplicity)
CREATE TABLE blobs (
    hash TEXT PRIMARY KEY,        -- BLAKE3 hash of content
    content BLOB NOT NULL,
    content_type TEXT NOT NULL,   -- MIME type
    size INTEGER NOT NULL,
    created_at TEXT NOT NULL      -- ISO 8601
);

CREATE TABLE objects (
    id TEXT PRIMARY KEY,          -- UUID
    hash TEXT NOT NULL,           -- FK to blobs.hash
    title TEXT,
    source TEXT,                  -- "email", "git", "user", "agent"
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    project_id TEXT,              -- FK to projects
    autonomy_level TEXT,          -- "routine"/"moderate"/"sensitive"/"dangerous"
    metadata TEXT                 -- JSON blob for flexible data
);

CREATE TABLE entities (
    id TEXT PRIMARY KEY,
    type TEXT NOT NULL,           -- "person", "project", "date", "topic", "location"
    name TEXT NOT NULL,
    metadata TEXT                 -- JSON
);

CREATE TABLE object_entities (
    object_id TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    relationship TEXT,            -- "mentions", "created_by", "assigned_to"
    PRIMARY KEY (object_id, entity_id)
);

CREATE TABLE temporal (
    object_id TEXT NOT NULL,
    event_type TEXT,              -- "created", "due", "completed", "scheduled"
    event_time TEXT NOT NULL,
    PRIMARY KEY (object_id, event_type)
);

-- Full-text search (SQLite FTS5, no external dependency)
CREATE VIRTUAL TABLE objects_fts USING fts5(
    title, content_text,
    content='objects',
    content_rowid='rowid'
);
```

**Vector Search (chromem-go for hackathon):**

```go
import "github.com/philippgille/chromem-go"

// Initialize in-memory vector DB
db := chromem.NewDB()
collection, _ := db.CreateCollection("objects", nil, nil)

// Add document with embedding
collection.AddDocument(ctx, chromem.Document{
    ID:       objectID,
    Content:  contentText,
    Metadata: map[string]string{"source": "email", "project": projectID},
    Embedding: precomputedEmbedding, // Or generate via embedding function
})

// Semantic search
results, _ := collection.Query(ctx, queryText, 10,
    chromem.WhereDocument(chromem.WhereDocumentContains, "budget"),
    chromem.WhereMetadata("source", chromem.WhereMetadataEquals, "email"),
)
```

**Embedding Pipeline:**

For the hackathon, pre-compute all embeddings for demo data and bundle them in the binary or data directory. This eliminates the need for a live embedding model at boot time.

For production: use Qdrant's built-in FastEmbed, or call llama-server's `/v1/embeddings` endpoint, or use a cloud embedding API (Anthropic, OpenAI, Cohere).

```
Hackathon flow:
    Pre-computed embeddings (build time) -> loaded at boot -> instant search

Production flow:
    Content -> BLAKE3 hash -> Dedup check -> Store blob
                                          -> Qdrant/llama-server embeddings
                                          -> Entity extraction (LLM)
                                          -> Store metadata + entity links
                                          -> Publish "data.ingested" on NATS
```

### FUSE Bridge

**Purpose:** Expose the semantic store as a virtual filesystem so traditional Unix tools (grep, cat, less, shell scripts) can interact with semantic data.

**Implementation:** Go + hanwen/go-fuse v2 (actively maintained, pure Go, full FUSE protocol support).

**Virtual Directory Structure:**

```
/semantic/
    /by-project/
        /agentos/
            /emails/
            /code/
            /notes/
    /by-date/
        /2026/
            /03/
                /24/
    /by-entity/
        /people/
            /sarah-chen/
        /topics/
            /architecture/
    /by-type/
        /email/
        /code/
        /document/
    /recent/              -- Last 50 items
    /search/              -- Magic directory: cd into query terms
        /budget+quarterly/ -- Returns matching results as virtual files
```

The FUSE bridge is **read-only** in v0.1. All write operations go through the semantic store API via NATS. This avoids complex conflict resolution between FUSE writes and direct API writes.

**For the hackathon: FUSE is a nice-to-have, not a must-have.** No demo scenario requires filesystem compatibility. Build it only if time permits. The architecture supports it cleanly whenever it is added.

```go
type SemanticFS struct {
    fuse.RawFileSystem  // Embed default no-op implementations
    store *SemanticStore
}

func (fs *SemanticFS) Readdir(cancel <-chan struct{}, input *fuse.ReadIn,
    out *fuse.DirEntryList) fuse.Status {
    // Translate path to semantic query
    // Return directory entries from semantic store
}

func (fs *SemanticFS) Read(cancel <-chan struct{}, input *fuse.ReadIn,
    buf []byte) (fuse.ReadResult, fuse.Status) {
    // Resolve path to object hash
    // Read blob content
}
```

### Layer 3: Integration Layer

**Architecture: Adapter pattern with capability-gated access**

Each external service gets an adapter implementing a standard interface:

```go
type IntegrationAdapter interface {
    Fetch(ctx context.Context, query Query) ([]DataObject, error)
    Push(ctx context.Context, action Action) (ActionResult, error)
    Capabilities() []string
}
```

**Adapters for v0.1 (mock data for hackathon):**

| Adapter | Interface | Mock Implementation |
|---------|-----------|---------------------|
| Email | `EmailProvider` | Pre-loaded synthetic emails in SQLite |
| Calendar | `CalendarProvider` | Pre-loaded synthetic events |
| Git | `GitProvider` | Real (local repos work in QEMU) |
| Finance | `FinanceProvider` | Synthetic transaction data |
| Health | `HealthProvider` | Synthetic wearable data (HR, sleep, steps) |

**Critical principle:** Mock adapters implement the SAME interface as real adapters. `MockEmailProvider` and `GmailProvider` both implement `EmailProvider`. This means switching from mock to real requires changing only the constructor, not the agent code.

```go
type EmailProvider interface {
    GetUnread(ctx context.Context) ([]Email, error)
    GetByID(ctx context.Context, id string) (*Email, error)
    Send(ctx context.Context, draft Draft) error
    Search(ctx context.Context, query string) ([]Email, error)
}

// Mock implementation
type MockEmailProvider struct {
    db *sql.DB  // SQLite with pre-loaded emails
}

// Real implementation (future)
type GmailProvider struct {
    client *gmail.Service
}
```

**Capability Enforcement:**

```go
func (r *Runtime) CheckCapability(agentID, capability string) error {
    agent := r.registry.Get(agentID)
    for _, cap := range agent.Config.Capabilities {
        if cap == capability {
            return nil
        }
    }
    return &CapabilityDenied{Agent: agentID, Capability: capability}
}

// Usage in agent code
func (a *EmailAgent) HandleRequest(ctx context.Context, msg Message) {
    if err := a.runtime.CheckCapability(a.ID(), "integration.email"); err != nil {
        a.Respond(ctx, msg, "I don't have permission to access email.")
        return
    }
    // ... proceed with email operations
}
```

### LLM Orchestration

**Architecture: LLM Gateway with pluggable backends + budget gating**

The LLM Gateway abstracts away whether inference is local or cloud-based. All agents call the gateway; they never call LLM providers directly.

```
Agent -> Scheduler -> Budget Check -> LLM Gateway -> Backend
                                                      |
                                          +-----------+-----------+
                                          |           |           |
                                     Claude API   llama-server  Fallback
                                     (primary)    (local, opt)  (cached)
```

**Backend Priority (hackathon):**

1. **Claude API** via `anthropic-sdk-go` -- Primary. Fast, high quality, streaming.
2. **Local llama-server** -- Optional. CPU inference on small model for offline/cost-saving.
3. **Cached responses** -- Fallback. Pre-generated responses for demo script.

```go
type LLMGateway struct {
    primary   LLMBackend  // Claude API
    fallback  LLMBackend  // llama-server or cached
    budget    *BudgetEnforcer
    scheduler *AgentScheduler
}

type LLMBackend interface {
    Chat(ctx context.Context, messages []Message, opts Options) (Response, error)
    Embed(ctx context.Context, texts []string) ([][]float32, error)
    StreamChat(ctx context.Context, messages []Message, opts Options) (<-chan Token, error)
}
```

**Cost Tracking:**

Every LLM call is wrapped by the budget enforcer:

```go
type BudgetEnforcer struct {
    mu      sync.Mutex
    budgets map[string]*AgentBudget  // Per-agent
    global  *GlobalBudget            // System-wide
}

type AgentBudget struct {
    TokensPerHour    int64
    TokensUsed       int64
    APICallsPerHour  int64
    APICallsUsed     int64
    ResetAt          time.Time
}

func (b *BudgetEnforcer) CanSpend(agentID string, estimatedTokens int64) bool {
    b.mu.Lock()
    defer b.mu.Unlock()

    ab := b.budgets[agentID]
    if time.Now().After(ab.ResetAt) {
        ab.TokensUsed = 0
        ab.APICallsUsed = 0
        ab.ResetAt = time.Now().Add(time.Hour)
    }

    return ab.TokensUsed+estimatedTokens <= ab.TokensPerHour
}
```

**Model Selection (hackathon):**

| Purpose | Recommended | Backup | Notes |
|---------|-------------|--------|-------|
| Chat/reasoning | Claude Haiku or Sonnet via API | Phi-3 mini local | API is faster for demo; local is free |
| Embeddings | Pre-computed at build time | nomic-embed-text local | Pre-compute eliminates runtime dependency |
| Intent classification | Keyword matching (no LLM) | Claude Haiku | Simple classifier is faster and more reliable |

### Layer 6: Human Interface (Conversational Shell)

**Framework: Bubble Tea v2 (Go TUI)**

Bubble Tea v2 uses the Elm Architecture (Model-Update-View), which naturally maps to the event-driven agent architecture: NATS messages become Bubble Tea `Msg` types, the TUI model updates in response, and the view re-renders.

**Shell Modes:**

| Mode | Trigger | Behavior |
|------|---------|----------|
| **Dashboard** | Default at boot | Morning briefing, status overview, pending items |
| **Focus** | User types "focus mode" | Single-task conversation, minimal interruptions |
| **Interrupt** | Agent needs approval | Modal overlay with approve/deny for sensitive actions |

**agentsh Architecture:**

```go
type ShellModel struct {
    conversation []ConversationEntry  // Chat history
    statusBar    StatusBarModel       // Agent states, budget, mode
    input        textinput.Model      // User text input
    mode         ShellMode            // Dashboard, Focus, Interrupt
    bus          *nats.Conn           // NATS connection
    viewport     viewport.Model       // Scrollable output area
}

type ConversationEntry struct {
    Source    string    // "user", "meta-agent", "email-agent", etc.
    Content  string    // Markdown content
    Time     time.Time
}

func (m ShellModel) Update(msg tea.Msg) (tea.Model, tea.Cmd) {
    switch msg := msg.(type) {
    case NATSMessage:
        // Agent published a response
        entry := ConversationEntry{
            Source:  msg.Source,
            Content: msg.Payload.Text,
            Time:    time.Now(),
        }
        m.conversation = append(m.conversation, entry)
        return m, nil

    case tea.KeyMsg:
        if msg.Type == tea.KeyEnter {
            text := m.input.Value()
            m.input.Reset()
            // Publish to NATS
            return m, publishToNATS(m.bus, "user.input", text)
        }

    case ApprovalRequest:
        // Switch to interrupt mode
        m.mode = ModeInterrupt
        m.pendingApproval = msg
        return m, nil
    }
    return m, nil
}

func (m ShellModel) View() string {
    // Render conversation viewport + status bar + input
    return lipgloss.JoinVertical(
        lipgloss.Left,
        m.renderConversation(),
        m.statusBar.View(),
        m.input.View(),
    )
}
```

### Layer 7: Meta-Agent

**Role:** The meta-agent is the "executive function" of the system. It does not own any domain -- it orchestrates across all domains.

**Responsibilities:**
1. **Intent Classification:** User says something -> meta-agent decides which domain agent handles it
2. **Cross-Domain Reasoning:** "You have a meeting at 2pm but your health agent flagged low energy -- suggest rescheduling"
3. **Resource Allocation:** Distribute LLM budget across agents based on current priorities
4. **Morning Briefing:** Aggregate status from all domain agents into a coherent summary
5. **World Model:** Maintain persistent context that accumulates over time

**Intent Classification (hackathon):**

For the hackathon, use keyword-based routing, not LLM-based. It is faster, more reliable, and deterministic:

```go
func (m *MetaAgent) ClassifyIntent(text string) string {
    text = strings.ToLower(text)
    switch {
    case containsAny(text, "email", "mail", "inbox", "message", "reply", "send"):
        return "agent.email.request"
    case containsAny(text, "calendar", "meeting", "schedule", "appointment"):
        return "agent.calendar.request"
    case containsAny(text, "project", "task", "code", "deploy", "pr", "commit"):
        return "agent.project.request"
    case containsAny(text, "health", "sleep", "heart", "exercise", "energy"):
        return "agent.health.request"
    case containsAny(text, "money", "finance", "budget", "subscription", "spend"):
        return "agent.finance.request"
    case containsAny(text, "focus", "interrupt", "quiet", "disturb"):
        return "system.mode"
    default:
        return "agent.meta.general"  // Meta-agent handles general chat
    }
}
```

For production, replace with LLM-based intent classification using a small, fast model.

**World Model (stored in semantic store):**

```json
{
    "user_profile": { "name": "...", "preferences": {} },
    "active_projects": [ { "id": "...", "status": "...", "priority": "..." } ],
    "pending_decisions": [ { "from": "finance-agent", "urgency": "low" } ],
    "recent_interactions": [ { "timestamp": "...", "summary": "..." } ],
    "energy_level": "medium",
    "focus_context": null,
    "session_log": [ { "action": "...", "agent": "...", "time": "..." } ]
}
```

---

## Patterns to Follow

### Pattern 1: Agent-as-Goroutine (not Agent-as-Process)

**What:** Agents run as goroutines inside the single runtime process, not as separate OS processes.
**When:** Always in this architecture.
**Why:** Goroutines are ~2KB vs. ~30MB per process. Shared memory access to semantic store and NATS. Microsecond spawn time. Go's scheduler handles preemption.

```go
type Agent interface {
    ID() string
    Config() AgentConfig
    Run(ctx context.Context, runtime *Runtime) error
}

// Each agent runs as a goroutine, subscribing to its NATS topics
func (a *EmailAgent) Run(ctx context.Context, rt *Runtime) error {
    sub, _ := rt.bus.Subscribe("agent.email.*", func(msg *nats.Msg) {
        go a.handleMessage(ctx, rt, msg)  // Handle in sub-goroutine
    })
    defer sub.Unsubscribe()
    <-ctx.Done()
    return nil
}
```

### Pattern 2: Content-Addressed Deduplication

**What:** All data stored by BLAKE3 hash of content. Same content = same hash = stored once.
**When:** Every data ingestion.
**Why:** Emails forwarded multiple times, documents referenced by multiple projects -- dedup saves storage and makes identity comparison trivial (hash equality).

### Pattern 3: Event-Driven Architecture via NATS

**What:** All communication is via NATS pub/sub. No direct function calls between agents.
**When:** All inter-agent and inter-layer communication.
**Why:** Loose coupling. Any agent can be replaced/upgraded without changing others. New agents subscribe to existing subjects. Full audit trail (NATS JetStream can persist messages). The TUI is just another subscriber.

### Pattern 4: Capability-Gated Access

**What:** Agents declare required capabilities at registration. Runtime enforces access before every privileged operation.
**When:** Every agent action that touches external resources or sensitive data.
**Why:** Prevents runaway agents from accessing data outside their domain. Makes security auditable. The email agent cannot read financial data.

### Pattern 5: Budget-Bounded Execution

**What:** Every agent has per-hour token and API call budgets. Exceeded = paused until hourly reset.
**When:** Every LLM call and external API call.
**Why:** Prevents the $47K runaway loop scenario documented in real-world multi-agent failures. Non-negotiable for any system with LLM API calls.

### Pattern 6: Tiered Autonomy

**What:** Every action has an autonomy classification. Routine actions execute silently. Sensitive actions require user approval via the interrupt mode overlay.
**When:** Every agent action that has external effects (sending email, modifying data, spending money).
**Why:** Balances agent power with human safety. Users trust the system more when they know dangerous actions require approval.

```go
type AutonomyTier int
const (
    Routine   AutonomyTier = iota  // Silent execution, logged
    Moderate                        // Notification in status bar
    Sensitive                       // Requires user approval (interrupt mode)
    Dangerous                       // Hard block, cannot be overridden
)
```

---

## Anti-Patterns to Avoid

### Anti-Pattern 1: Agent as PID 1

**What:** Making the agent runtime binary replace the Linux init process.
**Why bad:** PID 1 has special kernel responsibilities (zombie reaping, signal handling). If the Go binary crashes, kernel panics. No supervisor to restart it. Signal handling semantics differ from normal processes.
**Instead:** BusyBox init as PID 1 with `::respawn:/usr/bin/agentos` for auto-restart on crash.

### Anti-Pattern 2: Separate Process Per Agent

**What:** Spawning a new OS process for each agent.
**Why bad:** Memory overhead (~30MB per process), IPC serialization cost, slow spawn time, cannot share in-memory state (SQLite connections, vector indices).
**Instead:** Goroutines within a single process. Use subprocess only for isolated operations (e.g., running untrusted code).

### Anti-Pattern 3: Synchronous LLM Calls

**What:** Blocking the entire runtime while waiting for LLM inference.
**Why bad:** LLM inference takes 1-30 seconds. Blocking means no other agent can run, no UI updates, no heartbeats. The TUI freezes.
**Instead:** All LLM calls are non-blocking goroutines. The scheduler manages queuing. The TUI shows "thinking..." indicators. Stream responses token-by-token.

### Anti-Pattern 4: Hierarchical Filesystem as Primary Storage

**What:** Storing agent data as files in directories.
**Why bad:** Defeats the purpose of the semantic data layer. Files lack semantic metadata, embeddings, entity links, temporal awareness. Searching requires `find`/`grep` instead of vector similarity.
**Instead:** All data goes through the semantic store API. FUSE provides read-only filesystem views for compatibility.

### Anti-Pattern 5: Direct Agent-to-Agent Function Calls

**What:** Agent A calls functions on Agent B directly (Go method calls).
**Why bad:** Tight coupling. Cannot disable, upgrade, or replace agents independently. No audit trail. No budget enforcement on cross-agent calls.
**Instead:** All communication via NATS subjects. Agent A publishes to `agent.email.request`, email-agent subscribes and responds. Every message is logged and budget-tracked.

### Anti-Pattern 6: Loading Everything Eagerly at Boot

**What:** Loading all models, generating all embeddings, and fetching all external data before showing anything to the user.
**Why bad:** Boot time goes from 10s to 90s+. User stares at blank screen. Demo dies.
**Instead:** Show TUI immediately with static welcome. Load in background. Pre-compute everything possible at build time. Use progressive disclosure: show the briefing as data becomes available, not after all data is loaded.

### Anti-Pattern 7: CGO Dependencies

**What:** Using Go libraries that require CGO (C bindings).
**Why bad:** Breaks `CGO_ENABLED=0` static binary builds. Adds cross-compilation complexity. Introduces shared library dependencies in the buildroot image.
**Instead:** Use pure Go alternatives: `modernc.org/sqlite` (not `mattn/go-sqlite3`), `zeebo/blake3` (not C blake3), `chromem-go` (not CGO-bound vector DBs).

---

## Suggested Build Order

The build order is driven by the dependency graph and the hackathon demo-first principle: get the vertical slice working before going wide.

```
Phase 1: Foundation (Boot + Hello World)
    Layer 0: Buildroot image that boots in QEMU with KVM
    Layer 1: Minimal Go binary that prints to console
    Goal: QEMU boots -> Go binary runs -> text appears
    Validates: Build pipeline, cross-compilation, rootfs overlay

Phase 2: Runtime Skeleton + TUI
    Layer 1: agentd with embedded NATS, goroutine lifecycle
    Layer 6: Bubble Tea shell connected to NATS
    Goal: Boot -> TUI appears -> type text -> echo back via NATS round-trip
    Validates: Message bus, TUI rendering, agent<->UI communication

Phase 3: LLM Integration + First Intelligence
    Layer 1: LLM Gateway (Claude API via anthropic-sdk-go)
    Layer 1: Agent scheduler with budget enforcement
    Layer 7: Meta-agent with intent routing
    Goal: Type question -> meta-agent routes -> LLM answers -> TUI displays
    Validates: End-to-end intelligence pipeline, cost tracking

Phase 4: Semantic Data + Mock Integrations
    Layer 2: SQLite semantic store with content-addressing
    Layer 2: Vector search (chromem-go with pre-computed embeddings)
    Layer 3: Mock integration adapters (email, calendar, health, finance)
    Goal: "What did I work on?" answered from semantic store. Mock data visible.
    Validates: Data layer, integration architecture, semantic search

Phase 5: Morning Briefing + Domain Agents
    Layer 4: Project engine agent
    Layer 5: Life management agents (email, calendar, health, finance)
    Layer 7: Morning briefing aggregation
    Goal: Boot -> briefing appears with data from all mock sources
    Validates: Multi-agent orchestration, briefing generation

Phase 6: Polish + Full Demo Flow
    Layer 6: Dashboard/focus/interrupt mode switching
    Layer 7: Tiered autonomy demonstration
    Layer 1: Cost tracking display in status bar
    Layer 2: FUSE bridge (if time permits)
    Goal: Complete 60-second demo script runs flawlessly
    Validates: All P0 and P1 features integrated
```

**Dependency Graph:**

```
BusyBox init
    |
    +-> agentos (single Go binary)
            |
            +-> Embedded NATS server
            |       |
            |       +-> All agent goroutines subscribe
            |       +-> Bubble Tea TUI subscribes
            |
            +-> SQLite semantic store (in-process)
            |       |
            |       +-> chromem-go vector index (in-process)
            |       +-> FUSE bridge (optional, separate goroutine)
            |
            +-> Agent scheduler + budget enforcer
            |       |
            |       +-> LLM Gateway
            |               |
            |               +-> Claude API (primary)
            |               +-> llama-server (optional local)
            |               +-> Cached responses (fallback)
            |
            +-> Integration adapters (mock, in-process)
            |
            +-> Agent goroutines
                    |
                    +-> meta-agent
                    +-> email-agent
                    +-> calendar-agent
                    +-> project-agent
                    +-> health-agent
                    +-> finance-agent
```

---

## Scaling Considerations

| Concern | Hackathon (QEMU) | Future (real hardware) | Future (multi-user) |
|---------|-----------------|----------------------|---------------------|
| LLM inference | Cloud API (Claude) or small local model | GPU + larger local model | Cloud API with per-user keys |
| Semantic store | SQLite + chromem-go, ~100MB data | SQLite + Qdrant, ~50GB | PostgreSQL + Qdrant cluster |
| Message bus | Embedded NATS (in-process) | NATS server (dedicated process) | NATS cluster (multi-node) |
| Agent count | 5-8 goroutines | 20+ goroutines | Agent pools across machines |
| FUSE perf | Deferred (not needed for demo) | Adequate for single user | Consider 9p or virtio-fs |
| Boot time | <60s target (with KVM) | <10s with SSD + KVM | N/A (always-on server) |
| Binary size | ~30-50MB (single static binary) | Same + Qdrant (~100MB) | Containerized services |

---

## Integration Points

### Init -> Agent Runtime

BusyBox init spawns the single Go binary via `/etc/inittab` with `::respawn:` directive. The binary inherits a fully initialized Linux environment (filesystems mounted, networking up). The binary writes a PID file to `/var/run/agentos.pid` and logs to `/var/log/agentos.log`.

### Agent Runtime -> LLM Backends

The LLM Gateway component makes HTTP calls to either Claude API (remote, via `anthropic-sdk-go`) or llama-server (local, via standard HTTP client). The OpenAI-compatible API on llama-server means switching backends requires only changing the base URL and API key.

### Agent Runtime -> Semantic Store

Direct in-process Go function calls. The semantic store is a Go package imported by the runtime. No IPC, no serialization, no network overhead. The most frequent operation (data read/write) has zero communication cost.

### Agent Runtime -> FUSE Bridge

The FUSE bridge runs as a goroutine within the same process (possible with go-fuse v2). It has direct access to the semantic store via shared Go references. It subscribes to `data.ingested` on NATS for cache invalidation.

### Human Interface -> Agent Runtime

The Bubble Tea TUI runs in the same process, connected to NATS via the in-process client. User input publishes to NATS subjects; agent responses arrive as NATS messages that become Bubble Tea `Msg` types. This tight integration means zero-latency UI updates.

### External Services -> Integration Layer

Integration adapters make outbound HTTP/CLI calls via Go's `net/http` and `os/exec`. They are invoked by agents through the capability system. For the hackathon, mock adapters return data from pre-loaded SQLite tables.

---

## Sources

### Init System and Boot
- [BusyBox Init System](https://www.foxipex.com/2024/11/15/busybox-init-system-a-lightweight-approach-to-system-initialization/) - MEDIUM confidence
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html) - HIGH confidence
- [QEMU + Buildroot](https://petermalmgren.com/qemu-buildroot/) - MEDIUM confidence
- [Rethinking PID 1](https://0pointer.de/blog/projects/systemd.html) - HIGH confidence

### Agent Runtime and AIOS Research
- [AIOS: LLM Agent Operating System (COLM 2025)](https://arxiv.org/abs/2403.16971) - HIGH confidence
- [AIOS GitHub](https://github.com/agiresearch/AIOS) - HIGH confidence
- [Integrating AI into Operating Systems Survey](https://arxiv.org/html/2407.14567v3) - HIGH confidence
- [AI Agents Are Becoming Operating Systems](https://klizos.com/ai-agents-are-becoming-operating-systems-in-2026/) - MEDIUM confidence
- [AgentScope Runtime](https://github.com/agentscope-ai/agentscope-runtime) - MEDIUM confidence

### Message Bus (NATS)
- [NATS.io](https://nats.io/) - HIGH confidence
- [NATS Embedded Server](https://docs.nats.io/running-a-nats-service/configuration/embedding) - HIGH confidence
- [Performance Evaluation of Brokerless Messaging Libraries](https://arxiv.org/html/2508.07934v1) - HIGH confidence
- [D-Bus replacement by varlink](https://hackaday.com/2025/12/31/its-time-to-make-a-major-change-to-d-bus-on-linux/) - MEDIUM confidence

### Semantic Storage
- [sqlite-vec by Alex Garcia](https://github.com/asg017/sqlite-vec) - HIGH confidence
- [chromem-go](https://github.com/philippgille/chromem-go) - MEDIUM confidence
- [modernc.org/sqlite (pure Go)](https://pkg.go.dev/modernc.org/sqlite) - HIGH confidence
- [SQLite-Vector](https://www.sqlite.ai/sqlite-vector) - MEDIUM confidence

### FUSE Filesystem
- [hanwen/go-fuse v2](https://github.com/hanwen/go-fuse) - HIGH confidence
- [Semantic file system](https://en.wikipedia.org/wiki/Semantic_file_system) - MEDIUM confidence
- [FUSE Performance](https://www.usenix.org/system/files/conference/fast17/fast17-vangoor.pdf) - HIGH confidence

### LLM Inference
- [llama.cpp](https://github.com/ggml-org/llama.cpp) - HIGH confidence
- [llama-server](https://github.com/ggml-org/llama.cpp/blob/master/tools/server/README.md) - HIGH confidence
- [Anthropic Go SDK](https://github.com/anthropics/anthropic-sdk-go) - HIGH confidence

### Human Interface
- [Bubble Tea v2](https://github.com/charmbracelet/bubbletea) - HIGH confidence
- [Bubbles Components](https://github.com/charmbracelet/bubbles) - HIGH confidence
- [Lip Gloss](https://github.com/charmbracelet/lipgloss) - HIGH confidence

### Multi-Agent Architecture Failures
- [17x Error Trap in Multi-Agent Systems](https://towardsdatascience.com/why-your-multi-agent-system-is-failing-escaping-the-17x-error-trap-of-the-bag-of-agents/) - HIGH confidence
- [$47K Runaway Agent Loop](https://techstartups.com/2025/11/14/ai-agents-horror-stories-how-a-47000-failure-exposed-the-hype-and-hidden-risks-of-multi-agent-systems/) - MEDIUM confidence
