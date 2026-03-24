# Feature Landscape

**Domain:** AI-native operating system / agent orchestration platform (hackathon demo, QEMU-bootable)
**Researched:** 2026-03-24

## Table Stakes

Features users expect from an "AI-native OS" demo. Missing any of these and the demo feels like a shell script, not an operating system.

| Feature | Why Expected | Complexity | Notes |
|---------|--------------|------------|-------|
| **Boot-to-conversational-shell** | The defining moment -- QEMU boots and you see an AI interface, not a Linux login. Without this, it is just another Linux distro. | Medium | Buildroot + custom init can boot minimal Linux in under 1 second. The remaining 59 seconds are for agent runtime startup, LLM connection, and first briefing render. |
| **Conversational shell as primary UI** | If the AI is the OS, you must be able to talk to it. A CLI prompt that accepts natural language and returns structured responses. | Medium | Text-only for v0.1. Not a chat widget on a desktop -- the shell IS the desktop. AIOS provides both terminal and web UI; terminal-first is more authentic for an OS. |
| **Morning briefing on boot** | The "wow moment" that proves the OS is proactive, not reactive. Google CC, Claude Cowork, and every serious personal AI assistant does this. Without it, the user stares at a blank prompt. | Medium | Aggregates: calendar summary, task priorities, health snapshot, financial alert, weather. Simulated data sources for v0.1 are explicitly OK per PROJECT.md. |
| **Agent runtime daemon** | The core innovation claim. If agents are not actually running as managed processes with lifecycle states, the "OS" claim is hollow. Must show: agent spawning, status, completion. | High | AIOS demonstrates this is achievable -- scheduling, context switching, memory management for agents. Must support at least FIFO scheduling and agent status queries. |
| **Natural language command execution** | User says "check my email" and something happens. Even if it is mock data, the intent-to-action pipeline must work. At minimum: parse intent, route to agent, return result. | Medium | This is the equivalent of a shell executing commands. Without it, the conversational UI is just a chatbot, not an OS. |
| **Multiple concurrent agents visible** | The user must be able to see that multiple agents are running -- not just one chat thread. An `agents` or `ps` equivalent showing active agents with their states. | Low | AIOS supports up to 2000 concurrent agents; we need 3-5 visible ones for demo. Status: idle, running, waiting, completed, failed. |
| **Basic integration layer (mock)** | At least 3 mock integrations that demonstrate the architecture (email, calendar, weather/news). The point is proving the integration architecture, not real API connections. | Medium | PROJECT.md explicitly allows simulated data. Mock integrations must use the same interface that real integrations would use -- the architecture must be honest. |
| **Graceful error handling** | Agents fail, APIs timeout, LLMs hallucinate. If any failure crashes the demo or shows a Python traceback, the OS illusion breaks completely. | Medium | Circuit breakers per agent. Friendly error messages through the conversational shell. "I could not reach your email provider" not "ConnectionError: timeout". |

## Differentiators

Features that create the "pull out your phone and show someone" wow factor. Not expected, but transform a good demo into a memorable one.

| Feature | Value Proposition | Complexity | Notes |
|---------|-------------------|------------|-------|
| **Tiered autonomy with live demonstration** | Show the OS making a routine decision silently, notifying about a moderate one, and asking permission for a sensitive one -- all in the same demo flow. Anthropic's research on autonomy measurement validates this as a frontier pattern. | Medium | Four tiers: routine (silent), moderate (notification), sensitive (approval required), dangerous (hard block). The demo should trigger all four within 60 seconds. Example: auto-categorize email (silent), suggest rescheduling meeting (notify), attempt to send email (ask permission), refuse to delete all data (hard block). |
| **Semantic data layer query** | User asks "what did I work on last Tuesday?" and gets an answer from the semantic layer, not a file search. This is the filesystem replacement moment -- the paradigm shift made visible. | High | AIOS LSFS (ICLR 2025) achieved 15% retrieval accuracy improvement over traditional FS with 2.1x speed. Content-addressed storage + vector embeddings + temporal awareness. For demo: pre-loaded semantic data that responds to natural language queries about "your" history. |
| **Inter-agent communication visible** | Show two agents collaborating -- e.g., calendar agent detects a conflict, messages the email agent to send a reschedule request. The user sees the message bus activity. | Medium | A2A protocol (Google, Linux Foundation) is the industry standard for agent-to-agent communication. For v0.1, a simple structured message bus with logged events is sufficient. Visibility is the differentiator -- most platforms hide this. |
| **Live agent spawning from conversation** | User says "start monitoring my project" and a new agent visibly spawns, registers with the runtime, and begins executing. Shows the OS is dynamic, not pre-configured. | Medium | This is the "app installation" equivalent for an agent OS. The agent runtime must support on-demand agent creation with capability assignment. |
| **Cost/budget dashboard** | Show real-time token consumption, API call counts, and budget remaining per agent. 73% of enterprises report AI costs exceeding estimates. Showing cost awareness in the OS itself is a strong differentiator. | Low | AgentBudget and RelayPlane patterns: token budget per task, cost budget per agent, circuit breaker on overspend. For demo: a simple counter showing tokens used, cost estimate, budget remaining. |
| **Focus/interrupt mode switching** | User says "focus mode" and the OS suppresses non-critical agent notifications. "Interrupt me for urgent only." This demonstrates the OS managing human attention as a resource. | Low | Three modes: Dashboard (see everything), Focus (suppress non-critical), Do Not Disturb (critical only). Mode switching via natural language. |
| **End-of-day summary** | Bookend to morning briefing. "Here is what got done today, what is pending, what needs your attention tomorrow." Demonstrates temporal awareness and accumulated context. | Low | Requires the persistent world model to track what happened during the session. For demo: summarize all agent actions, decisions made, items deferred. |
| **Capability-based agent permissions** | Show that the email agent CANNOT access financial data. Explicit, visible permission boundaries per agent. This is OS-level security, not just LLM guardrails. | Medium | Per-agent capability lists: [read:email, write:email, read:calendar] but NOT [read:finance]. Permission denial visible in the interaction log. OWASP AI Agent Security Cheat Sheet validates this as critical. |

## Anti-Features

Features to explicitly NOT build for v0.1. Each is tempting but would consume time without proportional demo value, or would undermine the architecture.

| Anti-Feature | Why Avoid | What to Do Instead |
|--------------|-----------|-------------------|
| **Voice/speech interface** | Adds massive complexity (ASR, TTS, latency, error handling) for marginal demo improvement. Text is faster for demos and easier to debug. | Text-only conversational shell. Design the protocol layer (AG-UI pattern) so voice can be added later without architectural changes. |
| **Real API integrations** | Real Gmail/Calendar OAuth, real banking APIs would dominate development time with auth flows, rate limits, error edge cases. PROJECT.md explicitly calls this out of scope. | Mock integrations with identical interfaces. The MockEmailProvider must implement the same EmailProvider interface that GmailProvider would. Architecture honesty over feature quantity. |
| **GUI/graphical desktop** | Building a windowing system or web dashboard competes with Linux distros on their home turf. The paradigm shift IS that there is no desktop. | Terminal/text UI only. Structured output (tables, progress bars, status indicators) in the terminal. Rich TUI if time permits, but never a graphical desktop. |
| **Browser automation / computer use** | PROJECT.md explicitly prohibits this. Pixel-scraping is fragile, slow, and the wrong paradigm. Every AI assistant does this; AgentOS should not. | Direct API/CLI integration only. This is a core architectural principle, not a deferral. |
| **Plugin/extension marketplace** | Building discoverability, installation, trust verification for third-party agents is a product, not a feature. Massive scope creep. | Hardcoded set of agents for v0.1. Design the agent SDK so third-party agents are structurally possible, but do not build the marketplace. |
| **Multi-user support** | Authentication, authorization, user isolation, session management -- all essential for production, all irrelevant for a single-user hackathon demo. | Single-user, no auth. The OS boots into YOUR environment. Multi-user is a v0.3+ concern. |
| **Real health device integration** | Wearable APIs (Fitbit, Apple Health, Garmin) each have their own OAuth, data formats, rate limits. Simulated data proves the architecture. | Health agent with simulated data: heart rate, sleep, steps. Same HealthDataProvider interface that real integrations would use. |
| **Real financial integration** | Banking APIs (Plaid, Stripe) require business verification, sandbox environments, compliance considerations. Massive distraction for a demo. | Finance agent with simulated transactions. Same TransactionProvider interface for real Plaid integration later. |
| **Distributed/multi-node agent execution** | Agents running across machines adds networking, consensus, state sync complexity. Single QEMU VM is the target. | All agents run in a single process or set of processes within one VM. Design the message bus so it could bridge to remote agents, but do not implement it. |
| **Persistent storage across reboots** | Content-addressed storage with durability guarantees is a major engineering effort. For a demo, in-memory with pre-loaded data is fine. | Pre-loaded semantic data store that initializes on boot. Ephemeral but convincing. Design the storage interface for persistence later. |

## Feature Dependencies

```
Boot-to-shell
  |
  +-- Agent runtime daemon (must be running before anything else)
  |     |
  |     +-- Agent scheduler (FIFO minimum)
  |     |     |
  |     |     +-- Multiple concurrent agents
  |     |     +-- Live agent spawning
  |     |
  |     +-- Agent lifecycle management (spawn, run, complete, fail)
  |     |     |
  |     |     +-- Circuit breakers / budget enforcement
  |     |     +-- Cost tracking dashboard
  |     |
  |     +-- Capability system (permissions per agent)
  |           |
  |           +-- Permission denial visibility
  |
  +-- Conversational shell (must render before briefing)
  |     |
  |     +-- Natural language command execution
  |     |     |
  |     |     +-- Intent parsing → agent routing
  |     |
  |     +-- Focus/interrupt mode switching
  |     +-- Agent status display (`ps` equivalent)
  |
  +-- Integration layer (mock providers)
  |     |
  |     +-- Email provider (mock)
  |     +-- Calendar provider (mock)
  |     +-- Weather/news provider (mock)
  |     +-- Health data provider (mock)
  |     +-- Finance data provider (mock)
  |
  +-- Semantic data layer
  |     |
  |     +-- Content-addressed storage (in-memory for v0.1)
  |     +-- Vector embeddings for semantic search
  |     +-- Temporal awareness ("last Tuesday")
  |     +-- Entity extraction
  |
  +-- Morning briefing (depends on: integration layer, semantic data, conversational shell)
  |     |
  |     +-- End-of-day summary (depends on: session history, world model)
  |
  +-- Inter-agent communication bus
  |     |
  |     +-- Visible message log
  |     +-- Agent collaboration demo
  |
  +-- Tiered autonomy system
        |
        +-- Per-action risk classification
        +-- Notification/approval UI in conversational shell
```

## Critical Path for Demo

The minimum dependency chain for the "boot-to-briefing in 60 seconds" demo story:

```
Buildroot minimal Linux (< 1s boot)
  → Agent runtime daemon starts (< 5s)
    → Mock integration layer initializes (< 2s)
      → Conversational shell renders (< 1s)
        → Morning briefing agent executes (< 10s)
          → Briefing displayed to user
            → User interacts conversationally
```

Total budget: 60 seconds. Actual compute: ~20 seconds. Remaining 40 seconds are buffer for LLM inference latency (the dominant cost).

## MVP Recommendation

### Must Ship (demo is broken without these)

1. **Boot-to-conversational-shell** -- The first impression. QEMU boots, Linux is invisible, agent shell appears.
2. **Agent runtime with lifecycle management** -- At least 3 agents visible: briefing agent, email agent, calendar agent.
3. **Morning briefing** -- The "hero moment." Aggregates mock data into a personalized daily summary.
4. **Natural language command execution** -- User says something, an agent does something. At minimum 5 commands that work.
5. **Mock integration layer** -- Email, calendar, and one more (weather or health). Same interfaces as real providers.
6. **Graceful error handling** -- No crashes, no tracebacks. Every failure has a human-readable explanation.

### Should Ship (demo is good without, great with)

7. **Tiered autonomy demonstration** -- Show silent/notify/approve/block in one flow. Highest "wow per LOC" ratio.
8. **Inter-agent communication visibility** -- Show agents talking to each other. Unique to OS paradigm.
9. **Semantic data query** -- "What did I work on last week?" answered from semantic layer, not grep.
10. **Live agent spawning** -- User creates a new agent from conversation. Shows OS is dynamic.
11. **Cost tracking display** -- Token/API usage visible. Shows responsible AI design.

### Nice to Have (polish, not substance)

12. **Focus/interrupt modes** -- Quick to implement, demonstrates attention management.
13. **End-of-day summary** -- Bookend to morning briefing.
14. **Agent status dashboard** -- Rich TUI showing all agent states.
15. **Capability permission demo** -- Show an agent being denied access to data it should not see.

### Explicitly Deferred

- Voice interface (v0.2+)
- Real API integrations (v0.2+)
- GUI/graphical interface (never -- this is a terminal OS)
- Plugin marketplace (v0.3+)
- Multi-user (v0.3+)
- Persistent cross-reboot storage (v0.2+)
- Distributed agent execution (v0.4+)

## Feature Prioritization Matrix

| Feature | Demo Impact | Technical Risk | Implementation Effort | Priority Score |
|---------|-------------|---------------|----------------------|----------------|
| Boot-to-shell | 10 | Low | Medium | **P0** |
| Agent runtime daemon | 10 | High | High | **P0** |
| Morning briefing | 10 | Low | Medium | **P0** |
| NL command execution | 9 | Medium | Medium | **P0** |
| Mock integrations | 8 | Low | Medium | **P0** |
| Error handling | 8 | Low | Low | **P0** |
| Tiered autonomy demo | 9 | Low | Medium | **P1** |
| Inter-agent comms | 8 | Medium | Medium | **P1** |
| Semantic data query | 9 | High | High | **P1** |
| Live agent spawning | 7 | Medium | Medium | **P1** |
| Cost tracking | 6 | Low | Low | **P1** |
| Focus/interrupt modes | 5 | Low | Low | **P2** |
| End-of-day summary | 5 | Low | Low | **P2** |
| Agent status dashboard | 4 | Low | Medium | **P2** |
| Capability permission demo | 6 | Low | Medium | **P2** |

## Competitor Feature Analysis

### AIOS (Academic, GitHub: agiresearch/AIOS)

The closest direct competitor. ICLR 2025 paper on semantic filesystem.

| Feature | AIOS Has It | AgentOS Approach |
|---------|-------------|-----------------|
| Agent scheduling (FIFO, RR) | Yes | Match -- this is table stakes |
| Semantic filesystem | Yes (LSFS) | Match concept, simpler implementation for v0.1 |
| Multi-framework support (ReAct, AutoGen, etc.) | Yes | Skip -- single agent framework for v0.1 |
| LLM context switching | Yes | Skip for v0.1 -- single LLM backend |
| Agent memory management | Yes (LRU-K eviction) | Simplified -- in-memory, no eviction needed for demo scale |
| Tool management | Yes | Match -- integration layer serves this role |
| Access control | Yes (privilege-based) | Match -- capability system with visible permissions |
| Up to 2000 concurrent agents | Yes | Skip -- 3-10 agents sufficient for demo |
| Web UI + Terminal UI | Yes | Terminal only -- more authentic OS feel |

**AgentOS differentiation from AIOS:** AIOS is an academic project focused on LLM resource management. AgentOS is a "life operating system" focused on the human experience -- morning briefings, autonomy tiers, proactive assistance. AIOS manages agents; AgentOS manages your life through agents.

### Google CC (Personal AI Assistant)

| Feature | Google CC | AgentOS Approach |
|---------|-----------|-----------------|
| Morning briefing | Yes (email delivery) | Match -- but delivered at boot, in the OS itself |
| Calendar intelligence | Yes | Match via mock integration |
| Email triage | Yes | Match via mock integration |
| Proactive suggestions | Yes | Match -- tiered autonomy makes this visible |
| Multi-service integration | Yes (Google ecosystem) | Mock equivalents, but open architecture |

**AgentOS differentiation from Google CC:** CC is an assistant layer on top of Google services. AgentOS IS the operating system. CC sends you an email; AgentOS boots into the briefing.

### Lindy / Personal AI Assistants

| Feature | Lindy et al. | AgentOS Approach |
|---------|-------------|-----------------|
| 7000+ app integrations | Yes | Skip -- mock integrations proving architecture |
| No-code workflow builder | Yes | Skip -- conversational creation instead |
| Agent autonomy | Partial | Full tiered autonomy system |
| Cost tracking | No | Yes -- built into the OS |
| Inter-agent communication | Hidden | Visible -- a differentiator |
| Runs as an OS | No (SaaS) | Yes -- the defining difference |

**AgentOS differentiation from assistants:** These are SaaS tools running in a browser. AgentOS is the computer itself. The distinction between "AI assistant app" and "AI operating system" is the entire thesis.

## The 60-Second Demo Script (Feature Validation)

This script validates that all P0 features work together:

```
[0s]   QEMU starts. Black screen, then boot messages (brief).
[3s]   Conversational shell appears: "Good morning. Preparing your briefing..."
[8s]   Morning briefing renders:
         - 3 meetings today (calendar agent)
         - 5 priority emails, 2 need response (email agent)
         - Heart rate elevated last night, sleep below target (health agent)
         - Monthly subscription charges $247, $12 higher than usual (finance agent)
         - 2 PRs need review on your project (project agent)
[15s]  User: "Tell me more about those emails"
         → Email agent activates, shows summaries
[25s]  User: "Reply to the one from Sarah saying I'll be 10 minutes late"
         → Autonomy tier: moderate → notification: "I'll draft that reply"
         → Email agent drafts, shows preview
         → Autonomy tier: sensitive → "Send this email? [y/n]"
[35s]  User: "What did I work on last Tuesday?"
         → Semantic data layer query
         → Returns: project commits, meetings attended, documents edited
[45s]  User: "Start a new agent to monitor my deployment"
         → Live agent spawning visible
         → New agent appears in agent status
[55s]  User: "Focus mode"
         → Non-critical notifications suppressed
         → "Focus mode active. I'll only interrupt for urgent items."
[60s]  Demo complete. All P0 and P1 features demonstrated.
```

## Sources

### AI-Native OS and Agent Platforms
- [AIOS: LLM Agent Operating System (arXiv)](https://arxiv.org/html/2403.16971v5)
- [AIOS Semantic Filesystem (ICLR 2025)](https://proceedings.iclr.cc/paper_files/paper/2025/file/517eb19e99947f60afff0cf93e451825-Paper-Conference.pdf)
- [AI Agents Are Becoming Operating Systems (Klizos)](https://klizos.com/ai-agents-are-becoming-operating-systems-in-2026/)
- [ACM: Rethinking the Stack: AI-Native Operating Systems](https://cacm.acm.org/news/rethinking-the-stack-ai-native-operating-systems-and-tools/)
- [AI-Native OS: Procedural to Intent-Based to Ambient](https://etcjournal.com/2026/03/13/ai-native-operating-systems-from-procedural-to-intent-based-to-ambient/)

### Agent Orchestration and Protocols
- [Top AI Agent Protocols 2026: MCP, A2A, ACP (GetStream)](https://getstream.io/blog/ai-agent-protocols/)
- [AG-UI: Agent-User Interaction Protocol](https://docs.ag-ui.com/introduction)
- [MCP vs A2A Protocols (OneReach)](https://onereach.ai/blog/guide-choosing-mcp-vs-a2a-protocols/)
- [Deloitte: AI Agent Orchestration](https://www.deloitte.com/us/en/insights/industry/technology/technology-media-and-telecom-predictions/2026/ai-agent-orchestration.html)
- [Top 8 AI Agent Orchestration Platforms (Redis)](https://redis.io/blog/ai-agent-orchestration-platforms/)

### Autonomy and Security
- [Anthropic: Measuring AI Agent Autonomy](https://www.anthropic.com/research/measuring-agent-autonomy)
- [Human-in-the-Loop Patterns 2026 (MyEngineeringPath)](https://myengineeringpath.dev/genai-engineer/human-in-the-loop/)
- [NVIDIA: Sandboxing Agentic Workflows](https://developer.nvidia.com/blog/practical-security-guidance-for-sandboxing-agentic-workflows-and-managing-execution-risk/)
- [OWASP AI Agent Security Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/AI_Agent_Security_Cheat_Sheet.html)
- [Five Levels of AI Coding Agent Autonomy (Swarmia)](https://www.swarmia.com/blog/five-levels-ai-agent-autonomy/)

### Personal AI and Briefings
- [Google CC AI Assistant Daily Briefings](https://www.newsbytesapp.com/news/science/google-s-new-ai-agent-delivers-morning-briefings-rivals-chatgpt-pulse/story)
- [Claude Cowork Morning Briefing](https://petrvojacek.cz/en/blog/claude-cowork-daily-briefing/)
- [MCP Personal Assistant (GitHub)](https://github.com/paddumelanahalli/MCP-Personal-Assistant)

### Cost and Budget Control
- [AI Agent Cost Crisis (AICosts.ai)](https://www.aicosts.ai/blog/ai-agent-cost-crisis-budget-disaster-prevention-guide)
- [AgentBudget: Real-time Cost Enforcement](https://agentbudget.dev)
- [How to Stop AI Agent Cost Spirals (DEV)](https://dev.to/nebulagg/how-to-stop-ai-agent-cost-spirals-before-they-start-4ce7)

### Boot Time Optimization
- [Buildroot and QEMU Quickstart (PressReset)](https://pressreset.net/2013/09/buildroot-and-qemu-the-quickest-recipe-for-your-own-linux/)
- [Embedded Linux Fast Boot Techniques (Embetrix)](http://embetrix.com/2017/05/16/embedded-linux-fast-boot-techniques/)
