# RDC Relay — current roadmap

> Reconciled 2026-10-22. Old roadmap contained outdated v1.5.12/v1.5.16 baseline and obsolete “NEXT Spike 0”. It is preserved [as history](../history/ROADMAP_LEGACY.md), not a current instruction.

## Immediate release cycle — replacement 1.6.0 as clean distribution baseline

Owner and Architect decision (explicitly confirmed) 2026-11-27: retire automatic 1.5.18 migration and its individual-file update channel; complete the previously planned 1.6.1 fixes under public version 1.6.0. Keep the accepted Host/GUI architecture and existing security boundaries. Architecture retirement GO is confirmed; qualification and final release GO remain gates before public changes.

Sequence: complete diagnostics and quota refresh, Portable prerequisites, confirmed monitor/DPI and shortcut issues; retire obsolete distribution routes and integrate canonical GitHub owner; qualify exact Setup/Portable and single full-Host feed (including clean install, same-version repair, safe handling of legacy installations, future updates); then replace public 1.6.0 and clean old releases with preserved rollback artifacts. Existing 1.6.0 users are informed of manual replacement. No broad runtime rewrite in this cycle. The authoritative task scope, statuses and release gates are in [COORDINATION/BOARD.md](../../../COORDINATION/BOARD.md). Earlier roadmap phases below retain historical context and do not supersede this cycle.

## Phase A — Production baseline [DONE]
RDC Relay v1.5.18 released 2026-10-20, commit `5b1fdf58a8873d6cd781b0a835f8e208eb46dbfb` on `main`/`stable`. Pinned upstream `@wonderwhy-er/desktop-commander@0.2.52`. Existing regression and release-gate evidence is in CHANGELOG and historical worklog; no fresh runtime test claimed here.

## Phase B — Playbook governance [COMPLETE; MAINTAINED]
- Store Playbook routing, assigned roles, coordinated task IDs, context, decisions and design/research documents in the **development branch only**.
- Back up source records; import sanitized material into classified folders.
- Verify links, preserved sources and packaging exclusion. No product code/runtime changes.

## Phase B1 — Core stabilization before provider integration [NEXT]

**Decision scope:** On 2026-10-23 the owner approved *gradual, behavior-preserving strengthening* of the existing core before introducing a second provider. Draft architectural audits ([PR #3](https://github.com/1rubass1/RDC-Relay/pull/3), [PR #2](https://github.com/1rubass1/RDC-Relay/pull/2)) are evidence and proposals, not merged implementation.

Proceed one bounded task/PR at a time, with status/role ownership **only** in [COORDINATION/BOARD.md](../../../COORDINATION/BOARD.md):

1. **Characterization baseline — first executable task:** document current contracts of Remote start/stop/adoption/reconnect, actual log markers, tool success/failure, fault latching and update behavior. Build *isolated, deterministic fixtures/tests* against existing code, including edge cases, without starting/stopping the owner's production Remote. Preserve GUI and source behavior. Mark real-process routes NOT CHECKED until independently tested.
2. **Observation parsing seam:** extract only the smallest pure `Remote log → typed observation` step proven equivalent by the fixture suite. No upstream version change or UI redesign. Keep unknown inputs safe.
3. **Process ownership contract:** explicitly distinguish owned / adopted / external processes and avoid stopping unrelated or in-flight processes. Isolated process-tree/startup-delay/restart tests before changing `taskkill` or stale-GUI handling; no experiments against live Remote.
3a. **Tray/window host lifecycle (ARCH-015 / PROG-006):** owner corrected goal to **close/dispose the GUI instance, modify its code and reopen a fresh updated GUI** from tray while an independent host/supervisor and Remote keep working; the original same-Form Hide/Show design is superseded. Do **not** replace this with a second running GUI/Remote or reinitialize the updater. Existing no-window GUI mutex forced-kill heuristic conflicts with a deliberately hidden form and must become non-destructive before delivery. PROG-005A/REV-005A fake-only baseline **completed and accepted**. The owner now requires **explicit tray Exit to stop all verified managed Remote/launcher/children and supervisor/GUI**, without logging out or touching unrelated processes. **ARCH-016-P0/P0A research accepted; ARCH-016-P1 design contract written** for replaceable GUI and secure bounded IPC. Stage **PROG-006A-P1** first as fake-only transport and Host/GUI implementation with independent REV-006A-P1; **full product PROG-006A** remains blocked until the separate integration GO and OS/IPC verification. [P1 contract](../architecture/ARCH-016-P1-HOST-GUI-IPC-CONTRACT.md). Split delivery after gate: PROG-006A (new GUI-process launch, NotifyIcon host, no-kill singleton) → independent REV-006A; PROG-005B disposable-process test and REV-005B require separate authorization, followed by safe PROG-005 ownership/stop; then PROG-006B full Exit wiring and independent final Review. **No release with dummy Exit or a partially working shutdown.** [Tray contract](../architecture/TRAY-LIFECYCLE-DESIGN.md); PROG-005B/PROG-005/PROG-006B are blocked until safety gates.
4. **State/view separation:** only after tested observations/ownership, decouple `process alive`, `transport ready`, `executor ready`, `last tool success`, `latched fault` from WinForms rendering. Maintain visual acceptance and existing behavior.
5. **Release gates:** cover npx recovery in release tests if previously omitted, reduce unintended source mutation by build preparation, and independently review real UI routes and actual Setup/Portable/update artifacts **on a separately approved candidate**.

**Stop conditions:** any unapproved behavior change, test touching live Remote or sensitive data, undocumented API assumptions, or unverified process termination. Keep main/stable and published packages unchanged. Short instrument/CLI agents require **pre-approved delegated scope and budget** under the updated Playbook; assigning a board task alone isn't permission to launch.

### Playbook bootstrap refresh
Reviewed private Playbook `main@5cae0136c5eb` on 2026-10-23. The mandatory agent entrypoint has been **renamed** to `00_AI_AGENT_IF_YOU_SEE_THIS_READ_IT.md`. New Architect procedure chooses not only functional role but execution mode and sufficient available model/reasoning effort independently; **delegated CLI execution is allowed only within previously authorized scope**. User-project records remain in this repo, never in Playbook.

**Designer queue DES-002 (no active brief):** redesign application/desktop shortcut and future tray icon because the owner finds its current meaning unsatisfactory. Separate Designer + owner discovery should establish metaphor, small-size contrast and Windows light/dark behavior before any assets or code change. [Design intake](../design/README.md).

## Phase C — Secure transport feasibility [NOT YET GO]
1. Check a **supported AI client** and its actual MCP permissions first. The user's ChatGPT Plus plan does not provide documented full personal external MCP write/exec; Codex CLI/local stdio and other eligible clients are separate research paths. Visible plugin/Sites UI is not sufficient.
2. Only when a compatible client has been verified, prove authenticated public HTTPS → harmless fixed-response MCP tool using **that supported client**; never expose privileged local executor for a ping test.
3. Test TLS, token audience/scopes/expiry/revocation, absent/wrong creds, hostile Host/Origin, rate limit, shutdown and reconnect.
4. Define least-privilege tool allowlist, filesystem isolation and manual approval for dangerous operations; independent Reviewer gate.
5. Architect and owner decide GO / NO-GO before implementing provider architecture.

**Earlier evidence:** OpenAI Tunnel Spike 0 BLOCKED by workspace path; Spike 1 local HTTP/stdio PASS; public temporary ping PASS; ChatGPT plugin end-to-end NOT CHECKED. See [results matrix](../research/RESULTS_MATRIX.md).

## Phase D — Provider architecture [NOT STARTED]
After GO only: design/implement ConnectionProvider seam, normalized RdcEvent, health/fault state separation, process ownership, explicit recoverable switching and backwards compatibility. [Architecture](../architecture/OVERVIEW.md).

## Phase E — Security, provider UX and distribution [NOT STARTED]
Protected credential store, pin/provenance for binaries, packaging allowlists, tested migrations/update rollback, human acceptance of GUI and independent regression tests.

## Deferred
### Post-1.6.0 — technical debt and PowerShell runtime assessment (owner agreed, 2026-11-25)

Deferred, separate engineering cycle; no fixed date or target version. **Not a blocker for release 1.6.0.**

- Audit technical debt and maintainability: responsibility boundaries, duplicated/legacy code, coupling, complexity, test coverage and actual cost of change. Start with `Source/remote-window.ps1`, `Source/RdcOwnerRuntime.cs` and `Source/rc1-owner-gui.ps1`; distinguish active runtime routes from legacy compatibility code. File size alone is not evidence of debt.
- Assess feasibility and value of progressively eliminating PowerShell from the **end-user runtime** in favor of compiled C#/.NET components. Compare incremental migration against keeping the existing implementation, including startup time, memory, distribution size, compatibility and developer workflow. Preserve the accepted GUI, Host/GUI lifecycle, IPC/security contracts, Remote ownership, installer/update compatibility, and existing regression evidence. PowerShell may remain in development/build/test tooling; upstream Desktop Commander Remote still requires its own supported runtime.
- Produce a prioritized, evidence-based proposal before any implementation. Prefer small behavior-preserving steps over a wholesale rewrite; no framework change, code migration, version 2.0 commitment or new provider integration authorized by this note.

### Post-1.6.0 — competitor-informed improvement backlog (owner accepted for consideration, 2026-11-28)

This is an expandable candidate list for the next update, not an approved implementation scope, release version, deadline or replacement for Phase B1 and the technical-debt/PowerShell assessment above. After all three competitor reviews, consolidate overlapping ideas with the existing refactoring roadmap, assess dependencies, user value, risk and effort, and submit a bounded proposal to the owner/Architect. Task ownership and execution status belong only on the coordination board.

Source review #1: [Remote Commander Tray](https://github.com/PeterShanxin/Remote-Commander-Tray/tree/a69325559a0f11d6904ba531978e77946a1b178b). Static analysis only. Owner requires original RDC Relay implementations: learn from architectural principles and mechanisms; do not install/run competitor applications or copy/adapt their source code, assets or tests into RDC Relay. No additional network availability probes. Preserve the current product identity, strict Ready/authorization boundaries, accepted UI and independent Host/GUI lifecycle.

| Candidate | Provisional priority | Evaluation / acceptance direction |
| --- | --- | --- |
| NEXT-R01 — Privacy-safe copy diagnostics | High | One action exports a structured report of version, OS/runtime, process and connection state, last verified evidence/time, restart history and startup state as applicable. Exclude raw logs, tool arguments/results, paths identifying the user, account/device identifiers, authentication data and secrets. Test the exact clipboard payload. |
| NEXT-R02 — Sleep/resume handling | High | Use OS power notifications; mark pre-sleep connectivity evidence stale and let official Remote recover. Reconcile with the current quiet/working presentation and activity lease. Never infer new Ready from elapsed grace time, process liveness or absence of errors. Test repeated sleep/wake, network recovery and active calls without introducing network probes. |
| NEXT-R03 — Typed observation and state/view separation | High | Consolidate with Phase B1 steps 1, 2 and 4 and the maintainability audit. Extract pure parser, typed events, state transitions and sanitized presentation snapshots incrementally. Maintain process generation, ownership, identity and authorization isolation. Extend deterministic fixtures for upstream marker drift, tool payload isolation and recovery. No wholesale rewrite. |
| NEXT-R04 — Explicit expired-session feedback | Medium | Distinguish authorization required, renewal failed and ordinary transport faults in localized UI/journal; offer clear user-initiated recovery where supported. Preserve terminal auth boundaries; no silent logout, browser opening or new consent. Decide visual semantics with owner. |
| NEXT-R05 — Actionable notifications | Medium | Investigate sparse, deduplicated system notifications for situations requiring intervention (e.g. expired authorization, persistent startup failure). Avoid alerts for ordinary transient reconnects; respect user preferences and existing tray behavior. |
| NEXT-R06 — Compiled C#/.NET runtime feasibility | Strategic | Merge with existing PowerShell-runtime assessment, not a second migration project. Evaluate supported .NET versions (competitor uses .NET 8), deployment model, size, startup, memory, compatibility and maintenance; preserve the accepted UI and IPC/security contract. No framework/version commitment. |
| NEXT-R07 — Dynamic DPI-aware tray icons | Low / optional | Record the idea only; current accepted icon assets remain the default. Consider only with demonstrated DPI/accessibility benefit and owner-approved visual brief. |
| NEXT-R08 — Evidence provenance and crash recovery policy | Research | Assess distinct last-confirmed time, last-known state and current proof; compare existing process lifecycle with bounded/backoff restart and stalled-connection notifications. Retain original Remote as transport recovery authority. No automatic restart-policy change without review and approval. |
| NEXT-R09 — Test infrastructure optimization and automated release validation | High (owner accepted direction and priority, 2026-11-28) | Audit existing suites and runners; retain safety, behavior and artifact invariants, remove or archive change-specific exact palette/baseline checks only after coverage review. Reuse existing tests through one bounded development-only runner with fast/full/release profiles, pre-build source checks and post-build exact Setup/Portable checks, explicit PASS/FAIL/NOT CHECKED and nonzero exit for mandatory failures/skips; compact summary for AI and bounded local detailed logs, no automatic publication or live Remote actions. Preserve owner visual acceptance; target real DPI/GPU issues with proportionate regression tests instead of exhaustive aesthetic assertions. Exclude all test infrastructure from distributed payloads. No implementation started. |

**Rejected approach:** optimistic Online/Ready from Presence alone or quiet wake timeout; do not weaken the strict connection proof. No competitor code import, third-party app installation, or active internet probe.

**Already implemented, not new backlog items:** SR-02/03/04 status-write classification/deduplication, actual upstream log decorations and in-flight activity preservation (351109b); muted red/yellow GPU divider palette (e232b1e); owner-accepted full-width 7px software glass divider retaining its status during drag (d9b3539). These remain in the isolated fix branch; integration, independent review and exact packaged/live validation are separate release gates. Public v1.6.0 is unchanged.

**Source review #2 (2026-11-28):** [Desktop Commander Control Panel](https://github.com/M47E1/desktop-commander-control-panel/tree/c097250b2b490e6a4b9c01bd91b1949e807c71a8), MIT. Static source review only: C# WinForms/.NET Framework 4.x, Node.js supervisor and version-locked 0.2.51 preload adapter. `policy.mjs`, `preload.mjs`, `supervisor.mjs`, `settings.example.json`, `MonitorView.cs`, `test/policy.test.mjs`, `test/VisualRegression.cs`. No third-party app execution or code/assets/tests copied.

- **NEXT-R03/R08:** corroborates separating fresh evidence, process liveness and prior remote success. The panel requires six probe/ack flags for channel readiness and a recent completed external call with cloud terminal-status readback for verified status (configured 120 s TTL); readback is not proof of caller receipt. Its 2 s snapshots, 10 s active local canary and cloud nonce probes, extra cloud result readbacks, monkey-patching of private vendor modules and process-scoped proxy are **not adopted**: no extra internet probes, no unsupported internal coupling, no automatic proxy work. Its independently versioned events and replaceable atomic snapshot suggest an audit of RDC's existing evidence/IPC contracts, not a second journal. The panel's actual event files include device/tool names and are not suitable for direct diagnostics export (NEXT-R01).
- **NEXT-R04/R08:** explicit pause/auth/compatibility holds, active-call guard and retry budget persisted across supervisor restart are useful policy invariants to assess against RDC's current ownership/generation contract. Competitor uses 10/30/60/120/300 s backoff, sustained unhealthy threshold 120 s and five retries per rolling hour. Do not transplant thresholds, restart on probe failure, override user intent, or change original Remote recovery authority. Compare only with passive observations and bounded, verified ownership. Competitor source uses wall-clock evidence TTL and an unbounded historical event-file scan within the recent-file set; retain RDC's monotonic-age/rotation/bounded-read safeguards.
- **NEXT-R03/R05:** confirm actual outcomes in UI (pending/confirmed/failed or timeout, including startup readback), correlate request IDs and Host generation/revision; assess existing contract and implementation before proposing changes. Competitor's state/PID/timestamp comparisons are not a reliable replacement for request correlation. No new reconnect/probe button or redesign implied.
- **NEXT-R09 (owner revised):** retain useful targeted visual regression checks within the existing suite; no standalone visual test expansion. See the accepted test-infrastructure optimization candidate above.

**Research intake remaining:** Desktop Commander Windows Autoreconnect. Deduplicate and revisit provisional priorities after all reviews.

zrok/OpenZiti, a multi-device broker and a new execution engine require separate justification/approval; do not build them opportunistically.

The live role/task statuses reside **only** in [COORDINATION/BOARD.md](../../../COORDINATION/BOARD.md); this is strategic sequencing, not a competing task board.
