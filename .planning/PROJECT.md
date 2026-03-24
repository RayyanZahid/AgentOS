# AgentOS

## What This Is

AgentOS is an AI-native operating system where the AI agent IS the interface — not an app running on top of an old OS. It boots into a conversational environment backed by a semantic data layer, agent runtime, and direct API integrations, replacing the traditional desktop paradigm entirely. Built for a hackathon demo running in QEMU, with architecture designed for real hardware later.

## Core Value

The computer works for you — an AI agent orchestrates everything (projects, email, health, finances, devices) through direct programmatic access, eliminating the need for GUIs, file managers, and manual app-switching.

## Requirements

### Validated

(None yet — ship to validate)

### Active

- [ ] Boot into AI-native environment in QEMU where agent IS the interface
- [ ] Stripped Linux kernel via buildroot as invisible Layer 0
- [ ] Agent runtime daemon (PID 1 or immediately after init) with agent lifecycle management
- [ ] Agent scheduler with priorities, budgets, goals, and deadlines
- [ ] Capability system with explicit per-agent permissions
- [ ] Inter-agent communication via structured message bus
- [ ] Circuit breakers and budget enforcement for runaway agents
- [ ] Semantic data layer replacing hierarchical filesystem
- [ ] Content-addressed storage with automatic embedding and vector search
- [ ] Entity extraction and temporal awareness for all data
- [ ] FUSE interface for traditional program compatibility
- [ ] Integration layer with direct API/CLI access (email, calendar, git, cloud, financial, communication, health, smart home)
- [ ] Project engine with full GSD lifecycle per project
- [ ] Multi-project orchestration with tiered autonomy
- [ ] Code generation agents that write, test, and deploy autonomously
- [ ] Life management layer: health engine (wearable monitoring, burnout prediction, proactive intervention)
- [ ] Life management layer: financial engine (transaction categorization, tax prep, subscription auditing)
- [ ] Life management layer: time & relationship engine (calendar intelligence, follow-up automation)
- [ ] Conversational shell as primary human interface
- [ ] Dashboard, focus, and interrupt modes for the UI
- [ ] Morning briefing and end-of-day summary
- [ ] Meta-agent for cross-domain reasoning, resource allocation, and strategic recommendations
- [ ] Tiered autonomy: routine=silent, moderate=notification, sensitive=approval, dangerous=hard limits
- [ ] Persistent world model accumulating context over time
- [ ] Boot-to-briefing journey under 60 seconds in QEMU
- [ ] Privacy-first: all data local by default, cloud sync opt-in and encrypted
- [ ] Cost-aware: every API call, LLM token, cloud resource tracked and budgeted
- [ ] Graceful degradation when integrations fail

### Out of Scope

- Linux distro with AI tools installed — this is a fundamentally new OS paradigm, not a package collection
- Browser automation / computer use / pixel-scraping — all agent-to-service communication via APIs and CLIs
- Desktop software compatibility — not trying to run existing desktop apps
- UI polish competition — competing on paradigm shift, not visual aesthetics
- Real banking integration in v0.1 — architecture must support it, but mock data for hackathon
- Full health device integration in v0.1 — architecture must support it, simulated data for demo
- Mobile app — desktop/QEMU target only for now

## Context

- **Target**: Hackathon demo running in QEMU (primary dev/demo environment)
- **Kernel**: Stripped Linux via buildroot — minimal, invisible, just provides drivers/networking/process management
- **Architecture**: 8 layers — Hardware Abstraction → Agent Runtime → Semantic Data → Integration → Project Engine → Life Management → Human Interface → Meta-Agent
- **Agent Runtime**: The core innovation — this IS the operating system, not a process scheduler but an AGENT scheduler
- **Data Model**: Content-addressed, semantically embedded, project-associated, temporally-aware — replaces files-in-folders entirely
- **Integration Philosophy**: Direct API/CLI access to everything — never screenshots, never browser automation
- **Demo Story**: Boot QEMU → agent starts → morning briefing appears → user interacts conversationally → agents work in background
- **Future Hardware**: Raspberry Pi, x86-64 UEFI — architecture must be portable but not required for hackathon

## Constraints

- **Runtime**: Must boot and run in QEMU — no real hardware risk during development
- **Kernel**: Linux via buildroot — don't reinvent drivers, focus on agent layers
- **Integration**: APIs and CLIs only — never pixel-scraping, never browser automation, never "computer use"
- **Portability**: Agent runtime should be cross-platform (could eventually run on microkernel)
- **Privacy**: All data local by default, cloud sync opt-in and encrypted, no telemetry
- **Cost**: Every API call, token, resource tracked and budgeted — agents cannot spend without limits
- **Resilience**: Graceful degradation — never crash when an integration fails
- **Simplicity**: Minimum viable version of every component — innovation in architecture/intelligence, not complexity
- **Demo**: Boot-to-briefing in under 60 seconds in QEMU for hackathon
- **Honesty**: v0.1 won't have real banking/health integration — architecture supports it, demo uses simulated data

## Key Decisions

| Decision | Rationale | Outcome |
|----------|-----------|---------|
| Linux via buildroot for Layer 0 | Don't waste time on drivers — focus on agent layers that matter | — Pending |
| QEMU as primary dev/demo target | No real hardware risk, fast iteration, portable demos | — Pending |
| Agent runtime as PID 1 replacement | The agent scheduler IS the OS — not a process running on an OS | — Pending |
| Content-addressed semantic storage over filesystem | Data should be found by meaning, not by path | — Pending |
| APIs/CLIs only, no browser automation | Direct programmatic access is faster, more reliable, and more capable | — Pending |
| Tiered autonomy model | Balances agent power with human safety — routine tasks silent, dangerous actions require approval | — Pending |
| Conversational shell as primary UI | Thinnest possible interface layer — the AI IS the interface | — Pending |
| Simulated data for v0.1 integrations | Honest about limitations while proving architecture supports real integrations | — Pending |

---
*Last updated: 2026-03-24 after initialization*
