# Domain Pitfalls: AgentOS

**Domain:** AI-native operating system (buildroot Linux + agent runtime + semantic storage, targeting QEMU hackathon demo)
**Researched:** 2026-03-24
**Overall Confidence:** HIGH (multi-source verification across all domains)

---

## Critical Pitfalls

Mistakes that cause rewrites, demo failures, or project abandonment.

### Pitfall 1: Buildroot Configuration Hell -- The "One Change, Full Rebuild" Trap

**What goes wrong:** A developer changes a single kernel config option (e.g., adding a network driver), discovers the build is broken, and spends 45+ minutes on a full rebuild. This happens repeatedly because Buildroot does not detect what parts of the system should be rebuilt when configuration changes. Architecture, toolchain, or library dependency changes silently invalidate the entire build tree without warning.

**Why it happens:** Buildroot's design philosophy prioritizes simplicity over incremental build intelligence. When you change target architecture config, binary format, floating point strategy, or add a library that already-built packages could optionally use, Buildroot will not automatically rebuild dependent packages. It is the developer's responsibility to know when `make clean` is needed versus a partial rebuild.

**Consequences:**
- 30-60 minute rebuild cycles during active iteration
- Subtle runtime bugs from stale build artifacts (packages built against wrong library versions)
- Lost hours debugging "works on my machine" issues that are actually stale-cache problems

**Warning signs:**
- Runtime crashes that disappear after `make clean && make`
- Kernel panics on boot after "small" config changes
- Missing symbols or library version mismatches at runtime

**Prevention:**
1. Lock your buildroot defconfig EARLY. Use `make qemu_x86_defconfig` as baseline, then create a single custom defconfig overlay. Do not iterate on kernel config during feature development.
2. Enable ccache: `make menuconfig -> Build options -> Enable compiler cache`. This stores object files in `$HOME/.buildroot-ccache` and dramatically reduces rebuild times.
3. Enable experimental parallel builds: set `BR2_PER_PACKAGE_DIRECTORIES=y`, then build with `make -j$(nproc)`.
4. Set `BR2_JLEVEL` to `nproc + 1` for per-package parallelism.
5. Build the SDK/toolchain bundle once, reuse it. After the first build, cache it so toolchain rebuilds never happen.
6. Create a "golden image" buildroot config in Phase 1 that includes everything you will need. Add packages to the list upfront, not incrementally.
7. **Go-specific:** Since Go cross-compiles to static binaries on the host, buildroot only needs to provide the kernel, BusyBox, and FUSE support. The Go binary is injected via `BR2_ROOTFS_OVERLAY` without triggering any buildroot package rebuilds.

**Detection:** Track build times. If a build takes more than 5 minutes on a config-only change, you have stale cache or missing incremental build support.

**Phase mapping:** Phase 1 (Foundation). Get buildroot config locked and validated before writing any agent code.

### Pitfall 2: Agent-as-PID-1 Kills Your OS on Crash

**What goes wrong:** The agent runtime is configured as PID 1 (or immediately after init), and when the agent crashes, panics, or hangs, the entire system becomes unrecoverable. PID 1 has special kernel-level responsibilities that application code is not designed to handle.

**Why it happens:** PID 1 has two critical kernel-mandated responsibilities that normal applications do not implement:
1. **Signal handling:** The kernel does NOT deliver SIGTERM/SIGINT to PID 1 unless PID 1 explicitly registers signal handlers. An unhandled signal means the process cannot be killed gracefully.
2. **Zombie reaping:** PID 1 must call `waitpid()` on all orphaned child processes. If it does not, zombie processes accumulate until the process table fills, and no new processes can spawn.

If your agent runtime spawns child processes (sub-agents, tool executors, API callers) and does not reap them, the system fills with zombies. If the agent crashes without a supervisor, the kernel has no init process and the system halts.

**Consequences:**
- System hangs requiring hard reboot (QEMU kill + restart)
- Zombie process accumulation causing "cannot fork" errors
- Unresponsive to shutdown signals
- Demo-ending crashes with no recovery path

**Warning signs:**
- `ps aux` shows many zombie (Z state) processes
- Agent restart requires full QEMU reboot
- SIGTERM/SIGKILL to agent process has no effect

**Prevention:**
1. Do NOT make the agent runtime PID 1 directly. Use BusyBox init as PID 1, which handles signal forwarding and zombie reaping.
2. The init system spawns and supervises the agent runtime. If the agent crashes, init restarts it (`::respawn:` in BusyBox inittab).
3. Implement explicit signal handlers in Go: `signal.Notify(sigChan, syscall.SIGTERM, syscall.SIGINT)`.
4. Go's runtime handles zombie reaping if using `os/exec` with `cmd.Wait()`. Ensure all spawned subprocesses are waited on.

**Detection:** Run `ps aux | grep defunct` periodically during development. Any zombie processes indicate missing reaping.

**Phase mapping:** Phase 1 (Foundation). This is a boot architecture decision that must be correct from day one.

### Pitfall 3: The $47,000 Runaway Agent Loop

**What goes wrong:** Two or more agents enter a recursive conversation loop, each responding to the other's output indefinitely. Without budget enforcement, this burns through API tokens exponentially. A documented real-world case: a multi-agent research tool looped for 11 days unnoticed, generating a $47,000 API bill.

**Why it happens:** Multi-agent systems amplify errors. Research shows that in poorly coordinated "bag of agents" architectures, error amplification reaches 17x -- meaning a single agent producing a wrong output causes 17x the downstream damage as it propagates through the system. Agents responding to each other's outputs create positive feedback loops with no natural termination condition.

**Consequences:**
- Catastrophic API cost (hundreds to thousands of dollars in minutes during active development)
- System becomes unresponsive as all resources are consumed by the loop
- Demo failure due to exhausted API budget
- Token rate limiting kicks in, breaking all other agent functionality

**Warning signs:**
- Agent message bus shows rapidly increasing message count between the same two agents
- Token usage spikes without corresponding user requests
- Agent responses become repetitive or self-referential
- API rate limit errors start appearing

**Prevention:**
1. **Hard budget caps per agent per session.** Every agent gets a token budget (e.g., 10K tokens per task). When exhausted, the agent stops and reports "budget exceeded." Non-negotiable.
2. **Per-task turn limits.** No agent-to-agent conversation can exceed N turns (start with 5). After N turns, force human review or task failure.
3. **Circuit breakers.** If an agent fails more than 5 times in 2 minutes, open the circuit breaker. Redirect traffic away from that agent.
4. **Conversation deduplication.** If an agent is about to send a message substantially similar to one it sent in the last N turns, abort.
5. **Global system-wide token budget per minute.** Even if individual agents are within budget, cap total system spend.
6. **For hackathon: use a dedicated API key with a hard spend limit set at the provider level.** This is the ultimate backstop.

**Detection:** Real-time dashboard showing tokens-per-minute per agent. Alert if any agent exceeds 2x its expected baseline.

**Phase mapping:** Phase 2 (Agent Runtime). Budget enforcement and circuit breakers must exist before any multi-agent communication is enabled.

### Pitfall 4: "Impressive Architecture, Zero Working Demo" -- Hackathon Scope Death

**What goes wrong:** The team builds an elegant 8-layer architecture with beautiful abstractions but cannot demonstrate a single end-to-end user journey at demo time. Judges see a system diagram, not a working product. This is the most common hackathon failure mode for ambitious projects.

**Why it happens:** The AgentOS requirements list includes: 8 architectural layers, content-addressed storage, entity extraction, temporal awareness, FUSE interface, multi-project orchestration, code generation agents, health engine with burnout prediction, financial engine with tax prep, relationship engine, meta-agent for cross-domain reasoning, and more. Building even the scaffolding for all of this will consume the entire hackathon. Meanwhile, the core demo story -- "Boot QEMU, agent starts, morning briefing appears, user interacts conversationally, agents work in background" -- requires only 3-4 of these layers to actually function.

**Consequences:**
- No working demo at presentation time
- Judges cannot experience the product
- Technical sophistication is invisible without a demo
- Team morale crashes during final hours

**Warning signs:**
- More than 50% of time spent on architecture/abstractions vs. working features
- No end-to-end test of the demo flow exists by the halfway point
- Team members working on disconnected components that have not been integrated
- "We just need to wire it together" spoken after the halfway mark

**Prevention:**
1. **Demo-first development.** Define the exact 3-minute demo script BEFORE writing code. Every line of code must serve that demo.
2. **Vertical slice, not horizontal layers.** Build one complete path (boot -> agent starts -> greets user -> user asks question -> agent responds with real data) before building any second feature.
3. **The "T" strategy.** Go deep on one feature (the vertical bar of the T), then go wide with thin implementations of others (the horizontal bar). For AgentOS: nail the conversational boot experience, then add thin mock versions of morning briefing, email check, etc.
4. **Milestone: "Demo works" must happen at 50% of hackathon time.** The second half is for polishing and adding features to an already-working demo.
5. **Pre-record a backup demo video.** If the live demo fails, you have a fallback. Record it as soon as the first working version exists.

**Detection:** Can you run the demo script end-to-end right now? If no, you are behind.

**Phase mapping:** ALL phases. This is a meta-pitfall that must be addressed in project planning and enforced throughout.

### Pitfall 5: Boot Time Bloat -- Missing the 60-Second Target

**What goes wrong:** The buildroot image includes unnecessary kernel modules, services, and initialization steps that push boot time well beyond the 60-second target. In a demo context, a 90-second boot means judges are staring at a blank screen losing interest.

**Why it happens:** Default buildroot/kernel configs include drivers for hardware that does not exist in QEMU, filesystem checks, unnecessary service initialization, console output that blocks on framebuffer scrolling, and delay loop calibration. Each adds seconds.

**Consequences:**
- Exceeds 60-second boot-to-briefing target
- Demo starts with awkward waiting
- Judges form negative impression before seeing the product
- In extreme cases, boot never completes due to missing QEMU virtio drivers

**Warning signs:**
- Boot takes longer after adding packages
- Console output shows long pauses (hardware detection, filesystem checks)
- `dmesg` shows probing for nonexistent hardware

**Prevention:**
1. **Kernel config: strip ruthlessly.** Remove all hardware drivers except virtio (network + block). Build virtio drivers as built-in, not modules. Disable USB, sound, GPU, Bluetooth, WiFi, all real hardware drivers.
2. **Boot parameters:** Add `quiet` to kernel command line (skips console output). Use preset `lpj=` (loops-per-jiffy) to skip calibration delay.
3. **Filesystem:** Use initramfs (cpio) instead of ext4 for root -- faster to load into memory than mounting a block device. Or if using ext4, disable journaling and fsck on boot.
4. **Init system:** Use BusyBox init with a minimal rcS script. Do not use systemd -- it adds 5-15 seconds of service management overhead.
5. **Eliminate initramfs-then-pivot-root pattern** if possible. Boot directly to the root filesystem.
6. **QEMU flags:** Use `-enable-kvm` for hardware acceleration (massive speedup). Use `-m 512` or higher for adequate memory. Use `-smp 2` or more for parallel init.
7. **Measure continuously.** Add `printk` timestamps to kernel boot (`CONFIG_PRINTK_TIME=y`). Time every boot during development. Regression in boot time = immediate investigation.
8. **Go-specific advantage:** A static Go binary starts in <100ms. No interpreter startup, no module loading. The agent runtime itself is not the boot time bottleneck -- the kernel and init are.

**Detection:** Time every boot with `time qemu-system-x86_64 ...`. If it exceeds 30 seconds (half the budget), investigate immediately.

**Phase mapping:** Phase 1 (Foundation). Boot time must be validated before building anything on top.

---

## Go-Specific Pitfalls

Pitfalls specific to the recommended Go stack.

### Pitfall 6: CGO Dependencies Break Static Builds

**What goes wrong:** You pick a Go library that requires CGO (C bindings). Now `CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build` fails or produces a dynamic binary. Your buildroot image either needs a C toolchain installed, or the binary won't run because libc is missing.

**Why it happens:** Many popular Go libraries silently use CGO. The most common offenders: `mattn/go-sqlite3` (the most popular SQLite driver), `go-onnxruntime`, and any library wrapping a C/C++ library. Some standard library packages (`os/user`, `net`) also use CGO by default.

**Consequences:** Binary won't run in minimal buildroot rootfs. You discover this at integration time when the binary crashes with "not found" (the dynamic linker error, not the file itself).

**Prevention:**
1. Use `modernc.org/sqlite` instead of `mattn/go-sqlite3` -- it's a pure Go SQLite implementation, no CGO needed.
2. Use `zeebo/blake3` (pure Go) instead of the official BLAKE3 C bindings.
3. Test every dependency with `CGO_ENABLED=0 go build` before committing to it.
4. Run `go tool nm <binary> | grep cgo` to verify no CGO symbols are present.
5. Keep a CI step that builds with `CGO_ENABLED=0` -- catch regressions immediately.
6. Use `file <binary>` to verify "statically linked" appears in the output.

**Detection:** Binary runs fine on your development machine (which has libc) but fails in QEMU buildroot with "not found" or "No such file or directory" (confusingly, this is the linker error, not a file-not-found error).

**Phase mapping:** Phase 1 (Foundation). Verify static builds from day one.

### Pitfall 7: Goroutine Leaks in Agent Runtime

**What goes wrong:** An agent spawns a goroutine for a background task. The task hangs (waiting on a channel, blocking on I/O, infinite loop). The goroutine never exits. Over time, hundreds of leaked goroutines accumulate, consuming memory and causing the runtime to slow down or crash.

**Why it happens:** Go's goroutines are cheap to create and easy to forget. Unlike OS processes, they don't have automatic cleanup. A goroutine waiting on a channel with no sender will wait forever.

**Consequences:** Memory growth, CPU waste, eventual OOM kill in the resource-constrained QEMU environment (typically 512MB-2GB RAM).

**Prevention:**
1. Every goroutine must have a cancellation mechanism. Use `context.Context` with timeouts for all agent tasks.
2. Use `errgroup.Group` from `golang.org/x/sync/errgroup` to manage groups of goroutines with shared error handling and cancellation.
3. Implement a goroutine monitor that logs the current count periodically: `runtime.NumGoroutine()`.
4. Set hard timeouts on all LLM API calls (30 seconds max).
5. Agent lifecycle: when an agent is stopped, cancel its context, which propagates to all child goroutines.
6. In development, use the `goleak` library in tests to detect goroutine leaks.

**Detection:** `runtime.NumGoroutine()` growing over time. Memory usage increasing without corresponding data growth.

**Phase mapping:** Phase 2 (Agent Runtime). Build context-based cancellation into the agent framework from the start.

### Pitfall 8: Bubble Tea v2 Breaking Changes

**What goes wrong:** Bubble Tea v2 is a major rewrite. The module path changed from `github.com/charmbracelet/bubbletea` to `charm.land/bubbletea/v2`. Examples and tutorials from v1 don't work with v2. The renderer, keyboard handling, and event system all changed.

**Why it happens:** v2 is genuinely new (released late 2025/early 2026). Most documentation and community examples still reference v1.

**Prevention:**
1. Read the official v2 migration guide before starting.
2. Use v2 from the start -- don't build on v1 and migrate.
3. Check that bubbles (component library) has v2-compatible versions.
4. If v2 proves too unstable for the hackathon timeline, fall back to v1 which is still maintained and perfectly adequate.
5. Start with a minimal TUI (text input + scrollable output) and add features incrementally.

**Detection:** Import errors, API mismatches, or examples that don't compile.

**Phase mapping:** Phase 4 (Human Interface). Make the TUI framework decision early and stick with it.

---

## Technical Debt Patterns

Mistakes that do not kill the project immediately but accumulate into serious problems.

### Debt 1: God Agent Anti-Pattern

**What:** A single agent is given too many responsibilities -- handling user interaction, email integration, calendar management, file operations, code generation. The model's attention is diluted across too many domains, causing confusion and hallucinations.

**Prevention:** One agent, one domain. The meta-agent routes to specialist agents (email agent, calendar agent, code agent). Each specialist has a narrow system prompt and limited tool access. Start with 2-3 specialist agents maximum for the hackathon.

**Phase mapping:** Phase 2 (Agent Runtime design).

### Debt 2: Dumb RAG -- Context Window as Junk Drawer

**What:** All data (documents, emails, calendar entries, notes) is dumped into the vector database and retrieved indiscriminately for every query. The LLM receives 20 irrelevant context chunks for a simple "what's the weather?" question. Research shows this causes high-confidence hallucinations -- the model confidently generates wrong answers from noisy context.

**Prevention:** Context precision. Retrieve only what is needed. Use metadata filtering (type, date range, project association) before vector similarity. Less context often produces better results than more context. For hackathon: start with NO RAG and add it only when a specific feature requires it.

**Phase mapping:** Phase 3 (Semantic Data Layer).

### Debt 3: Polling Tax -- Burning API Calls Checking for Changes

**What:** Agents poll external APIs (email, calendar) on intervals to detect changes, wasting 95% of API calls on "nothing changed" responses. This burns through API quotas and never achieves real-time responsiveness.

**Prevention:** Event-driven architecture from the start. Use webhooks where available. For services without webhooks, use long-polling or batch-check on user-initiated triggers rather than background polling. For hackathon: do not poll at all. Fetch data on-demand when the user asks for it.

**Phase mapping:** Phase 4 (Integration Layer).

### Debt 4: Hardcoded API Keys and Endpoints

**What:** API keys, model names, and endpoint URLs embedded directly in source code. When an API key is rotated, the model endpoint changes, or the team switches LLM providers, code changes are required.

**Prevention:** All configuration in environment variables or a single config file loaded at boot. In Go, use `os.Getenv()` or a config struct loaded from a TOML/YAML file. Model selection, API keys, endpoints, and budget limits are all runtime configuration, not compile-time constants.

**Phase mapping:** Phase 1 (Foundation) -- config system.

---

## Integration Gotchas

### Gotcha 1: LLM API Latency Variance Breaks Synchronous Flows

**What:** LLM API calls have highly variable latency: 200ms to 30+ seconds depending on model, load, and prompt complexity. Code that assumes "response comes back in ~1 second" will hang, timeout, or leave the user staring at a frozen interface.

**Impact:** LLM API calls fail 1-5% of the time due to rate limits, timeouts, and server errors. For a 10-step agent workflow at 85% per-step reliability, end-to-end success rate drops to ~20%.

**Prevention:**
1. All LLM calls are async (goroutines with context timeouts in Go). Set configurable timeouts (start at 30s, reduce as you learn actual latency).
2. The Anthropic Go SDK includes built-in retry logic. Configure it: retry on 429 (rate limit), 500/502/503/504 (server). Do NOT retry on 400 (bad request) or 401 (auth).
3. 3-5 retries maximum. Log every retry for observability.
4. Show a "thinking..." indicator to the user during LLM calls via Bubble Tea spinner component. Never freeze the UI.
5. For hackathon: pre-warm the LLM connection on boot by sending a simple health-check prompt.

**Phase mapping:** Phase 2 (Agent Runtime) -- all LLM communication goes through a single gateway with retry/timeout/budget logic.

### Gotcha 2: Output Token Cost Multiplier

**What:** Output tokens cost 3-10x more than input tokens across all major LLM providers, and reasoning models (thinking/chain-of-thought) generate 10-80x more tokens than non-reasoning models for the same answer. A system that works within budget with a simple model can blow the budget 50x when switched to a reasoning model.

**Prevention:**
1. Use model routing: simple questions go to fast/cheap models (Claude Haiku), complex reasoning goes to expensive models (Claude Sonnet/Opus). This is the single highest-impact cost optimization.
2. Set `max_tokens` on every API call via the Anthropic SDK. Never allow unbounded output generation.
3. Track cost per agent, per task, per session. Display running totals during development.
4. For hackathon: use Claude Haiku for routine tasks. Reserve expensive models for the demo "wow moment."

**Phase mapping:** Phase 2 (Agent Runtime) -- model router and budget tracking.

### Gotcha 3: FUSE Performance Cliff

**What:** FUSE (Filesystem in Userspace) adds significant overhead due to kernel/userspace context switches. For 4K random writes, FUSE achieves only ~20% of native filesystem performance. Every file operation triggers `getxattr` calls for security capabilities, effectively doubling write traffic.

**Prevention:**
1. FUSE is a compatibility layer, not the primary data path. Agents should use the semantic storage API directly. FUSE is only for legacy tool compatibility.
2. If FUSE is needed for demo, cache aggressively. go-fuse v2 supports kernel caching hints via `EntryOut.SetEntryTimeout()`.
3. For hackathon: defer FUSE entirely. No traditional program needs filesystem compatibility in the demo. Build it later if needed.
4. If FUSE is implemented, never use it for high-frequency operations (logging, temp files, build artifacts).

**Phase mapping:** Phase 3 (Semantic Data Layer) -- FUSE is a nice-to-have, not a must-have.

### Gotcha 4: chromem-go Beta Instability

**What:** chromem-go (the recommended embedded Go vector database for MVP) is beta software (pre-v1.0). It may introduce breaking API changes, data format changes, or reliability issues between versions.

**Prevention:**
1. Wrap chromem-go behind an interface (`VectorStore`) so it can be swapped for Qdrant client without changing agent code.
2. Keep Qdrant Docker running in development as a fallback.
3. Pin the chromem-go version in go.mod and don't update without testing.
4. For the MVP, a simple in-memory map with cosine similarity can serve as an even simpler fallback if chromem-go proves unreliable.

**Phase mapping:** Phase 3 (Semantic Data Layer).

### Gotcha 5: NATS Embedded Server Memory in Constrained Environment

**What:** NATS embedded in the Go process adds memory overhead. With JetStream (persistence) enabled, NATS allocates memory for message storage. In a QEMU VM with 512MB-2GB RAM, this can be significant.

**Prevention:**
1. Start without JetStream. Use basic pub/sub only for the MVP.
2. Enable JetStream later when persistence is actually needed.
3. Set memory limits on the embedded NATS server configuration.
4. Monitor total process memory: `runtime.ReadMemStats()`.

**Phase mapping:** Phase 2 (Agent Runtime).

---

## Performance Traps

### Trap 1: Embedding Generation Bottleneck

**What:** Every piece of data ingested into the semantic storage layer needs an embedding vector generated. If the system tries to embed all data on ingestion, it creates a bottleneck that blocks data availability.

**Prevention:**
1. Embed asynchronously. Data is immediately available by content hash; embedding and indexing happen in the background.
2. Batch embedding requests. Most embedding APIs support batch requests which are dramatically cheaper and faster than individual calls.
3. Cache embeddings. The same content always produces the same embedding. Content-addressed storage makes this natural -- if the hash exists, skip embedding.
4. For hackathon: pre-compute embeddings for demo data. Do not generate embeddings live during the demo.

**Phase mapping:** Phase 3 (Semantic Data Layer).

### Trap 2: Vector Search on Tiny Datasets Is Pointless

**What:** Vector similarity search adds value when you have thousands+ of items and cannot use exact keyword matching. For a hackathon demo with 10-50 pre-loaded items, a simple keyword search or even hardcoded lookups will be faster, more reliable, and easier to debug than a full vector search pipeline.

**Prevention:**
1. Start with simple retrieval (keyword match, metadata filter). Add vector search only when the dataset exceeds what simple search can handle.
2. For hackathon: use SQLite FTS5 (full-text search) for keyword search. Add vector search only if you have a specific demo scenario that requires semantic similarity.
3. The "semantic storage" architecture can exist without vector search being the retrieval mechanism. Content-addressed storage + metadata + FTS5 is already a paradigm shift from hierarchical filesystems.

**Phase mapping:** Phase 3 (Semantic Data Layer).

### Trap 3: QEMU Without KVM Is 10-50x Slower

**What:** QEMU without KVM (hardware virtualization) runs in full software emulation mode. Boot time goes from 5 seconds to 60+ seconds. Runtime performance becomes unusable.

**Prevention:**
1. On Linux hosts: always use `-enable-kvm` flag.
2. On Windows with WSL2: KVM is available inside WSL2 with nested virtualization enabled. Use `--accel kvm` if supported, or `--accel whpx` for Windows Hypervisor Platform.
3. On Windows without WSL2: use `-accel whpx` (Windows Hypervisor Platform) or `-accel hax` (HAXM). Verify acceleration is actually active in boot log.
4. If no hardware acceleration is available, reduce kernel size aggressively and pre-build everything possible to minimize runtime computation.
5. **Test on the actual demo machine early.** If the demo laptop does not support virtualization acceleration, you need to know immediately, not at demo time.

**Phase mapping:** Phase 1 (Foundation). Verify KVM/acceleration on day one.

---

## Security Mistakes

### Mistake 1: Agent Runtime Has Root Access to Everything

**What:** The agent runtime runs as root (because it is near PID 1) and all agents inherit full system access. A misbehaving agent (or a prompt injection) can `rm -rf /`, write to kernel memory, or exfiltrate data.

**Prevention:**
1. Run the Go agent binary as a non-root user. BusyBox init starts as root, then drops privileges before launching the agent daemon.
2. Implement the capability system described in the requirements: explicit per-agent permissions.
3. For hackathon: at minimum, run agents as a non-root user. Capability enforcement can be simplified (allowlist of tools per agent) without full namespace isolation.

**Phase mapping:** Phase 2 (Agent Runtime) -- capability system design.

### Mistake 2: LLM Prompt Injection via User Input or External Data

**What:** User input or data from external APIs (email bodies, calendar descriptions) is passed directly into LLM prompts without sanitization. An attacker (or accidental prompt-like text in an email) causes the agent to execute unintended actions.

**Prevention:**
1. Separate user/data content from system instructions using proper message formatting (system/user/assistant roles in the Anthropic SDK).
2. Never interpolate external data directly into system prompts. Use the user message role for all external content.
3. For sensitive actions (file deletion, sending emails, financial operations), require explicit user confirmation regardless of agent confidence.
4. The tiered autonomy model in the requirements (routine=silent, sensitive=approval, dangerous=hard limits) is the correct pattern. Implement it.

**Phase mapping:** Phase 2 (Agent Runtime) -- must be designed in, not bolted on.

---

## UX Pitfalls

### Pitfall: The Blank Screen of Death

**What:** The system boots, the agent runtime starts, but nothing appears on screen for 10-30 seconds while the LLM generates the initial greeting/briefing. The user (or judge) sees a blank terminal and assumes it is broken.

**Prevention:**
1. Print a static welcome message IMMEDIATELY on boot, before any LLM call. In Go, this is the first thing the Bubble Tea model renders.
2. Show progressive loading: "Connecting to services... Checking email... Building briefing..."
3. Stream LLM responses token-by-token using the Anthropic SDK's streaming API. The user sees text appearing in real-time.
4. Have a pre-generated fallback greeting if the LLM call fails or times out.

**Phase mapping:** Phase 4 (Human Interface). Critical for demo.

### Pitfall: Conversational Dead Ends

**What:** The user asks something outside the agent's capabilities, and the agent either hallucminates a response, says "I can't do that" with no guidance, or enters an error state.

**Prevention:**
1. Design explicit "I don't know" responses that suggest what the agent CAN do.
2. Maintain a visible list of capabilities: "I can check your email, manage your calendar, review your projects, or answer questions about your data."
3. For hackathon: script the demo conversation. Know exactly what questions will be asked and ensure those paths work flawlessly. Have 2-3 "off-script" responses ready for judge questions.

**Phase mapping:** Phase 4 (Human Interface).

---

## "Looks Done But Isn't" Checklist

Things that appear complete during development but fail during demo or real use.

| Feature | Looks Done When... | Actually Done When... |
|---------|-------------------|----------------------|
| Boot-to-briefing | System boots and shows a greeting | Boots in <60s, greeting uses real data, gracefully handles LLM timeout |
| Conversational shell | Agent responds to a typed question | Agent handles follow-ups, context, errors, unknown inputs, and streaming |
| Semantic storage | Data goes in and comes back out | Data is retrievable by content, metadata, time range, AND survives reboot |
| Email integration | Agent can read one email | Agent handles empty inbox, API errors, large inboxes, HTML content, and rate limits |
| Agent scheduling | Two agents run | Agents have budgets, circuit breakers, isolation, and do not starve each other |
| Morning briefing | Static briefing text appears | Briefing aggregates from multiple sources, handles partial failures, streams to user |
| Multi-agent communication | Agents can send messages to each other | Messages are typed, bounded, do not loop, and have timeout/failure handling |
| Cost tracking | Token count is logged somewhere | Per-agent, per-task, per-session costs are visible, alerting exists, hard limits enforced |
| Graceful degradation | Error messages appear on failure | System continues functioning with reduced capability when any single integration fails |

---

## Recovery Strategies

What to do when things go wrong during the hackathon.

### Recovery 1: LLM API Goes Down During Demo

**Immediate:** Switch to a pre-cached response set. Before the demo, run through the entire demo script and cache every LLM response. If the API goes down, serve cached responses.

**Backup:** Pre-record a video of the demo working. Switch to video with narration.

**Prevention:** Use multiple LLM providers. If Claude is down, fall back to OpenAI or Google. Implement this as a model router in the agent runtime. The Anthropic Go SDK makes the API calls; add a fallback that uses `net/http` to call an OpenAI-compatible endpoint.

### Recovery 2: QEMU Won't Boot on Demo Machine

**Immediate:** Have a pre-recorded boot video. SSH into a remote machine that does work and screen-share.

**Prevention:** Test on the actual demo machine at least 24 hours before the demo. Bring a backup laptop. Have the QEMU image on a USB drive.

### Recovery 3: Agent Enters Infinite Loop During Demo

**Immediate:** The context-based cancellation should allow killing a runaway agent without killing the whole runtime. If that fails, Ctrl+C the agent, and BusyBox init will respawn it.

**Prevention:** Hard turn limit on all agent interactions. Demo mode flag that limits all agent interactions to 3 turns maximum.

### Recovery 4: Demo Data is Missing or Corrupt

**Immediate:** Have a script that regenerates all demo data from scratch in <30 seconds.

**Prevention:** Demo data is version-controlled, generated by a deterministic Go script, and loaded fresh on every boot. Never depend on persistent state for the demo.

---

## Phase-Specific Warnings

| Phase Topic | Likely Pitfall | Mitigation | Severity |
|-------------|---------------|------------|----------|
| Buildroot/Boot (Phase 1) | Config changes trigger full rebuilds; 45-min rebuild loops | Lock defconfig early, enable ccache, verify KVM acceleration on day 1 | CRITICAL |
| Buildroot/Boot (Phase 1) | Boot time exceeds 60s target | Strip kernel config ruthlessly, use `quiet` boot, BusyBox init (not systemd), measure continuously | CRITICAL |
| Buildroot/Boot (Phase 1) | CGO dependency breaks static Go build | Test CGO_ENABLED=0 from day one, use pure Go libraries | CRITICAL |
| Agent Runtime (Phase 2) | Agent-as-PID-1 crash = system death | Use BusyBox init as PID 1, agent as supervised child process | CRITICAL |
| Agent Runtime (Phase 2) | Runaway agent loop burns tokens/money | Hard per-agent budgets, turn limits, circuit breakers, provider-level spend cap | CRITICAL |
| Agent Runtime (Phase 2) | Goroutine leaks consume memory | context.Context + errgroup from the start, monitor NumGoroutine() | HIGH |
| Agent Runtime (Phase 2) | God Agent tries to do everything, hallucinates | One agent per domain, narrow system prompts, limited tool access per agent | HIGH |
| Semantic Data (Phase 3) | chromem-go beta instability | Interface abstraction, Qdrant Docker fallback ready | MEDIUM |
| Semantic Data (Phase 3) | Over-engineering vector search for 50 demo items | Start with SQLite FTS5, add vector search only if needed | MEDIUM |
| Semantic Data (Phase 3) | FUSE performance kills I/O-heavy operations | FUSE is compatibility layer only; agents use native API; defer FUSE for hackathon | MEDIUM |
| Human Interface (Phase 4) | Bubble Tea v2 breaking changes from v1 tutorials | Use v2 from start, check bubbles compatibility, fallback to v1 if needed | MEDIUM |
| Human Interface (Phase 4) | Blank screen during LLM call = "is it broken?" | Immediate static welcome, progressive loading, streaming responses | HIGH |
| Integration (Phase 5) | API polling burns quotas, never achieves real-time | Event-driven or on-demand fetch; no background polling for hackathon | MEDIUM |
| Integration (Phase 5) | External API failure crashes entire system | Graceful degradation: each integration failure is contained, system continues with reduced capability | HIGH |
| Demo (Phase 5) | Live demo failure with no recovery path | Pre-record backup video, cache demo responses, test on demo machine 24h early | CRITICAL |
| Overall Architecture | Scope creep: building 8 layers instead of 1 working demo | Demo-first development, vertical slice, "demo works" milestone at 50% of time | CRITICAL |
| Overall Architecture | Python vs Go stack conflict with prior research | Decide language before Phase 1, reconcile ARCHITECTURE.md | CRITICAL |

---

## Sources

### Buildroot and Boot Optimization
- [Buildroot User Manual](https://buildroot.org/downloads/manual/manual.html) -- official documentation on rebuild behavior and ccache
- [Speeding Up Buildroot Build Process](https://www.nayab.dev/linux/buildroot/speed-up-buildroot-build.html) -- ccache and parallel build configuration
- [Bootlin Boot Time Optimization Training](https://bootlin.com/doc/training/boot-time/boot-time-slides.pdf) -- comprehensive embedded Linux boot optimization
- [Boot Time Optimization for Embedded Linux](https://theembeddedkit.io/blog/boot-time-embedded-linux/) -- kernel stripping, quiet boot, initramfs strategies
- [QEMU + Buildroot Setup](https://petermalmgren.com/qemu-buildroot/) -- QEMU-specific buildroot configuration

### PID 1 and Process Management
- [PID1 in Containers](https://www.marcusfolkesson.se/blog/pid1-in-containers/) -- signal handling and zombie reaping responsibilities
- [Demystifying the Init System](https://felipec.wordpress.com/2013/11/04/init/) -- PID 1 kernel expectations

### Go-Specific
- [Building Static Go Binaries](https://eli.thegreenplace.net/2024/building-static-binaries-with-go-on-linux/) -- CGO_ENABLED=0 patterns
- [Build a Linux Kernel Running Only a Go Binary](https://remy.io/blog/custom-built-kernel-running-go-binary/) -- Go as init system
- [Bubble Tea v2 Discussion](https://github.com/charmbracelet/bubbletea/discussions/1374) -- v2 changes and migration
- [chromem-go](https://github.com/philippgille/chromem-go) -- beta status and limitations

### Multi-Agent System Failures
- [Why Your Multi-Agent System is Failing: 17x Error Trap](https://towardsdatascience.com/why-your-multi-agent-system-is-failing-escaping-the-17x-error-trap-of-the-bag-of-agents/) -- error amplification in uncoordinated agent systems
- [AI Agent $47,000 Failure](https://techstartups.com/2025/11/14/ai-agents-horror-stories-how-a-47000-failure-exposed-the-hype-and-hidden-risks-of-multi-agent-systems/) -- runaway agent loop real-world case study
- [Why Multi-Agent LLM Systems Fail (arXiv)](https://arxiv.org/html/2503.13657v1) -- 14 identified failure modes with solutions
- [90% of AI Agent Projects Fail](https://dev.to/nebulagg/why-90-of-ai-agent-projects-fail-and-the-patterns-that-fix-it-1dma) -- common failure patterns and fixes

### LLM Cost and Integration
- [LLM Token Optimization 2026](https://redis.io/blog/llm-token-optimization-speed-up-apps/) -- token cost reduction strategies
- [Handling Timeouts and Retries in LLM Systems](https://dasroot.net/posts/2026/02/handling-timeouts-retries-llm-systems/) -- retry strategies and circuit breakers
- [Retries, Fallbacks, Circuit Breakers in LLM Apps](https://portkey.ai/blog/retries-fallbacks-and-circuit-breakers-in-llm-apps/) -- comprehensive resilience patterns

### FUSE and Storage
- [To FUSE or Not to FUSE (USENIX)](https://www.usenix.org/system/files/conference/fast17/fast17-vangoor.pdf) -- academic performance analysis
- [sqlite-vec](https://github.com/asg017/sqlite-vec) -- lightweight embedded vector search for SQLite
- [Common Pitfalls with Vector Databases](https://dagshub.com/blog/common-pitfalls-to-avoid-when-using-vector-databases/) -- indexing, scalability, query construction mistakes

### Hackathon Strategy
- [8 Tips for Hackathon Demo](https://medium.com/upstate-interactive/8-tips-to-a-successful-hackathon-demo-and-presentation-4d1ae83415ad) -- backup demos, scope management, presentation strategy
