# Roadmap: AgentOS

## Overview

AgentOS delivers an AI-native operating system that boots in QEMU and presents a conversational agent interface instead of a traditional desktop. The roadmap builds bottom-up: a bootable foundation, then the agent runtime and communication infrastructure, then the data and integration layers, then domain agents that deliver the morning briefing demo milestone, then differentiators (autonomy tiers, inter-agent collaboration), and finally demo hardening. Every phase delivers a testable vertical slice. The 50% checkpoint (Phase 7) must produce a working boot-to-briefing demo; everything after that is enhancement and polish.

## Phases

**Phase Numbering:**
- Integer phases (1, 2, 3): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [ ] **Phase 1: Bootable System Foundation** - QEMU boots buildroot Linux with supervised Go binary, no user-visible Linux
- [ ] **Phase 2: Agent Runtime Core** - Agent scheduler with lifecycle management, priorities, and goroutine-based agents
- [ ] **Phase 3: Message Bus & LLM Gateway** - Embedded NATS for inter-agent messaging and Claude API integration with cost controls
- [ ] **Phase 4: Conversational Shell** - Bubble Tea v2 terminal UI as the primary and only interface
- [ ] **Phase 5: Semantic Data Layer** - Content-addressed storage with full-text and vector search over pre-computed demo data
- [ ] **Phase 6: Mock Integrations** - Email, calendar, health, and finance mock providers implementing real interfaces
- [ ] **Phase 7: Domain Agents & Morning Briefing** - Meta-agent routes intent to domain agents; morning briefing streams on boot (50% DEMO MILESTONE)
- [ ] **Phase 8: Tiered Autonomy** - Four autonomy tiers (silent/notify/approve/block) classifying and gating every agent action
- [ ] **Phase 9: Inter-Agent Communication** - Visible agent-to-agent collaboration with structured messages and audit trail
- [ ] **Phase 10: Error Hardening & Demo Polish** - Bulletproof demo with cached responses, backup video, and verified boot time

## Phase Details

### Phase 1: Bootable System Foundation
**Goal**: System boots in QEMU from a minimal buildroot image into a supervised Go binary with no visible Linux
**Depends on**: Nothing (first phase)
**Requirements**: BOOT-01, BOOT-02, BOOT-03, BOOT-04, BOOT-05, BOOT-06, BOOT-07
**Success Criteria** (what must be TRUE):
  1. Running `make` in buildroot produces a bootable QEMU image with a minimal kernel (virtio only)
  2. QEMU boots to a running Go binary in under 10 seconds with KVM/WHPX acceleration
  3. No kernel messages, login prompts, or Linux artifacts are visible to the user -- boot is silent
  4. The Go binary is a single static executable (verified via `file` showing "statically linked") injected via rootfs overlay
  5. If the Go binary crashes, BusyBox init automatically restarts it within seconds
**Plans**: 2 plans

Plans:
- [ ] 01-01-PLAN.md -- Environment setup, buildroot configuration, and first bootable QEMU image
- [ ] 01-02-PLAN.md -- Go binary with boot loading sequence, build scripts, and end-to-end verification

### Phase 2: Agent Runtime Core
**Goal**: Agent scheduler manages goroutine-based agents with observable lifecycle states and priority-based scheduling
**Depends on**: Phase 1
**Requirements**: AGNT-01, AGNT-02, AGNT-04, AGNT-05, AGNT-06
**Success Criteria** (what must be TRUE):
  1. Agents can be registered and transition through lifecycle states (REGISTERED, STARTING, RUNNING, SUSPENDED, STOPPED)
  2. The scheduler runs agents as goroutines with priority levels (CRITICAL/HIGH/NORMAL/LOW) and respects priority ordering
  3. A "ps" equivalent command lists all running agents with their current states
  4. Agent spawning and state changes are visible in real-time output
  5. Every agent goroutine runs with a cancelable context and shuts down cleanly when canceled
**Plans**: TBD

Plans:
- [ ] 02-01: TBD
- [ ] 02-02: TBD

### Phase 3: Message Bus & LLM Gateway
**Goal**: Agents communicate via embedded NATS and access Claude API through a budget-enforced gateway with circuit breakers
**Depends on**: Phase 2
**Requirements**: NATS-01, NATS-02, NATS-03, NATS-04, LLM-01, LLM-02, LLM-03, LLM-04, LLM-05, LLM-06
**Success Criteria** (what must be TRUE):
  1. NATS server runs embedded inside the Go binary with no external daemon required
  2. Agents exchange structured messages via NATS pub/sub topics and the TUI can send/receive via NATS
  3. All agent-to-agent messages are logged in a full audit trail
  4. An agent can call the LLM gateway and receive a streaming response from Claude API
  5. Per-agent token budgets are enforced at the gateway -- an agent exceeding its budget is denied further LLM calls
**Plans**: TBD

Plans:
- [ ] 03-01: TBD
- [ ] 03-02: TBD

### Phase 4: Conversational Shell
**Goal**: Users interact with the system exclusively through a Bubble Tea v2 terminal UI that renders immediately on boot
**Depends on**: Phase 3
**Requirements**: SHEL-01, SHEL-02, SHEL-03, SHEL-04, SHEL-05, SHEL-06
**Success Criteria** (what must be TRUE):
  1. A Bubble Tea v2 terminal UI renders as the primary and only interface when the system boots
  2. A static welcome message appears immediately on boot before any LLM call is made
  3. User can type natural language input and receive structured agent responses
  4. LLM responses stream token-by-token to the TUI (not delivered as a block)
  5. An agent status bar is visible showing active agents and their current states
**Plans**: TBD

Plans:
- [ ] 04-01: TBD
- [ ] 04-02: TBD

### Phase 5: Semantic Data Layer
**Goal**: All data is stored in a content-addressed semantic store with full-text and vector search, queryable by meaning and time
**Depends on**: Phase 1
**Requirements**: DATA-01, DATA-02, DATA-03, DATA-04, DATA-05, DATA-06, DATA-07
**Success Criteria** (what must be TRUE):
  1. Data is stored with BLAKE3 content-addressed hashing and retrievable by hash
  2. Natural language queries return relevant results via FTS5 full-text search
  3. Semantic similarity search works via the VectorStore interface using pre-baked embedding vectors
  4. Pre-computed demo dataset (emails, calendar events, health metrics, finance transactions) loads from disk at boot
  5. Queries referencing relative time ("last Tuesday", "this week") return temporally correct results
**Plans**: TBD

Plans:
- [ ] 05-01: TBD
- [ ] 05-02: TBD

### Phase 6: Mock Integrations
**Goal**: Four domain mock providers supply realistic synthetic data through the same interfaces real providers would implement
**Depends on**: Phase 5
**Requirements**: INTG-01, INTG-02, INTG-03, INTG-04, INTG-05, INTG-06
**Success Criteria** (what must be TRUE):
  1. MockEmailProvider returns synthetic inbox data (sender, subject, body, timestamps)
  2. MockCalendarProvider returns synthetic events (title, time, attendees, conflicts)
  3. MockHealthProvider returns synthetic vitals (heart rate, sleep duration, step count)
  4. MockFinanceProvider returns synthetic transactions (amount, merchant, category, date)
  5. All mock providers implement the same Go interface that real providers would use -- swapping mock for real requires no agent code changes
**Plans**: TBD

Plans:
- [ ] 06-01: TBD
- [ ] 06-02: TBD

### Phase 7: Domain Agents & Morning Briefing
**Goal**: Domain agents answer questions about email, calendar, health, and finance; the morning briefing aggregates all domains on boot (50% DEMO MILESTONE)
**Depends on**: Phase 4, Phase 6
**Requirements**: AGNT-03, BREF-01, BREF-02, BREF-03, BREF-04, BREF-05, META-01, META-02, META-03, META-04, SHEL-07, ERR-03, ERR-04
**Success Criteria** (what must be TRUE):
  1. At least 5 domain agents run concurrently (briefing, email, calendar, health, finance) and are visible in the agent status bar
  2. The morning briefing executes automatically on boot, aggregates data from all domain agents in parallel, and streams a coherent summary to the TUI
  3. The meta-agent classifies user intent via keyword routing and dispatches to the correct domain agent -- at least 5 natural language commands work reliably
  4. Unknown user intents are handled gracefully with a conversational response rather than an error
  5. When an integration fails, the system produces a friendly message ("I couldn't reach your email provider") and continues functioning with reduced capability
**Plans**: TBD

Plans:
- [ ] 07-01: TBD
- [ ] 07-02: TBD
- [ ] 07-03: TBD

### Phase 8: Tiered Autonomy
**Goal**: Every agent action is classified into one of four autonomy tiers and gated accordingly -- from silent execution to hard block
**Depends on**: Phase 7
**Requirements**: AUTO-01, AUTO-02, AUTO-03, AUTO-04, AUTO-05, AUTO-06, AUTO-07
**Success Criteria** (what must be TRUE):
  1. Four autonomy tiers are implemented: routine (silent), moderate (notification), sensitive (approval required), dangerous (hard block)
  2. Every agent action is classified into a tier before execution
  3. Routine actions execute silently; moderate actions show a TUI notification; sensitive actions prompt for user approval; dangerous actions are blocked with an explanation
  4. All four tiers are demonstrable within a single 60-second demo flow
**Plans**: TBD

Plans:
- [ ] 08-01: TBD
- [ ] 08-02: TBD

### Phase 9: Inter-Agent Communication
**Goal**: Agents collaborate on tasks via structured messages, and users can observe the collaboration in real-time
**Depends on**: Phase 7
**Requirements**: COMM-01, COMM-02, COMM-03
**Success Criteria** (what must be TRUE):
  1. Agents send structured messages to other agents via NATS topics for collaborative tasks
  2. The inter-agent message log is visible in the TUI -- users can see agents talking to each other
  3. At least one demo scenario shows two agents collaborating (e.g., calendar conflict triggers email agent to propose a reschedule)
**Plans**: TBD

Plans:
- [ ] 09-01: TBD

### Phase 10: Error Hardening & Demo Polish
**Goal**: The demo is bulletproof -- cached responses for offline operation, backup video, verified boot time, and all errors are human-readable
**Depends on**: Phase 8, Phase 9
**Requirements**: ERR-01, ERR-02, ERR-05, LLM-07, DEMO-01, DEMO-02, DEMO-03, DEMO-04
**Success Criteria** (what must be TRUE):
  1. No raw error messages (Go panics, tracebacks, stack dumps) are ever shown to the user -- all errors are human-readable
  2. Individual agent failures are contained -- one agent crashing does not affect other agents or the TUI
  3. The complete 60-second demo script runs end-to-end reliably with cached LLM responses (works even if Claude API is down)
  4. Boot time is measured and verified under 60 seconds on actual demo hardware
  5. A pre-recorded backup demo video exists as fallback
**Plans**: TBD

Plans:
- [ ] 10-01: TBD
- [ ] 10-02: TBD

## Progress

**Execution Order:**
Phases execute in numeric order: 1 -> 2 -> 3 -> 4 -> 5 -> 6 -> 7 -> 8 -> 9 -> 10
Note: Phases 5-6 can run in parallel with Phases 2-4 (no dependency overlap).

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 1. Bootable System Foundation | 0/2 | Planning complete | - |
| 2. Agent Runtime Core | 0/2 | Not started | - |
| 3. Message Bus & LLM Gateway | 0/2 | Not started | - |
| 4. Conversational Shell | 0/2 | Not started | - |
| 5. Semantic Data Layer | 0/2 | Not started | - |
| 6. Mock Integrations | 0/2 | Not started | - |
| 7. Domain Agents & Morning Briefing | 0/3 | Not started | - |
| 8. Tiered Autonomy | 0/2 | Not started | - |
| 9. Inter-Agent Communication | 0/1 | Not started | - |
| 10. Error Hardening & Demo Polish | 0/2 | Not started | - |
