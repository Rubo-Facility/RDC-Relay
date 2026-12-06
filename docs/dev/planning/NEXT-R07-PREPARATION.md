# NEXT-R07 — Procedural tray graphics and bounded attention preparation

2026-12-01 · Programmer 10 · source characterization / design proposal, not implemented.

## Scope and source identity

Owner requested a preparation-only pass across R02/R05/R07 before separate implementation, specifically to use existing SVG geometry as the procedural basis. Keep 1.6.1 UI, brand, control, ownership and IPC unchanged. Implementation order R02 → R05 → R07; no framework migration or debt refactor. Inspected clean reconciled STARMER worktree at d4903cceed8c6b000c0082e709a3b7fea82f0e06 (baseline product integration 463d4254a616cac19d44843060fa53ddf4a95044, Full 1707/1707 PASS). No code changes, new runtime tests or live tray operations.

STARMER local project Design directory contains 64 tray SVG files (eight main states/phases × eight sizes 16/20/24/32/40/48/64/256), three main-icon SVG files and one separate wordmark SVG. The committed Assets/TrayV04Final has the approved manifest, README and 49 ICO files; local SVG/PNG design originals are not tracked there. All 49 local final-kit ICO hashes match the committed manifest. DES-002, owner-approved 2026-11-12. Preserve historical assets and design provenance. Before implementation bring the verified minimal SVG geometry reference(s) into the development-only asset provenance, with hashes and comparison to approved ICO; no arbitrary SVG parser or external downloads at runtime. The committed wordmark SVG is a different asset (pixel-run paths); not the tray geometry.

Ready SVG SHA256 at 256: 6D0784FA4DDA57E93B4072D7D6D5A584B1E38D55A02ADD4DE97CA0724EA4DC37; at 32: 6BC5677335E396BC5C2A0175F0C668A3EF9CB437E1ECF3355188178A1E5C5692. Existing Source/RdcTrayV04.bin 213037 bytes, SHA256 64A4009133FFB5B7CC89BD71D85B37BA2897EE5C7A715BC3C3C014625CEC3B23. 49 multi-size ICO × 7 sizes = 343 PNG images. Generate-TrayV04FinalBundle.py attests manifest, exact ICO bytes, dimensions, CRC, animation sequence; it packs existing frames, not generates vector geometry.

## Exact geometric characterization

All 64 inspected tray SVG have viewBox 0 0 32 32, exactly two closed paths with the same d within each size class; group transform translate(16 16) scale(1.17) translate(-16 -16), first path translate(-0.6 0.6), second rotate(180 16 16) translate(-0.6 0.6). No center element. Three unique contours across all 128 paths: 16px, 20px, and 24px or larger. Small-size gap adjustments are essential; do not simply scale the 256px contour down.

Canonical path for >=24px:
```svg
M 3.75735931 20.24264069
L 3.75735931 13.41421356
A 4 4 0 0 1 4.92893219 10.58578644
L 9.34314575 6.17157288
A 4 4 0 0 1 12.17157288 5
L 19.82842712 5
A 4 4 0 0 1 22.65685425 6.17157288
L 26.82842712 10.34314575
L 22.58578644 14.58578644
L 19.19038059 11.19038059
A 0.65 0.65 0 0 0 18.73076118 11
L 13.26923882 11
A 0.65 0.65 0 0 0 12.80961941 11.19038059
Z
```

Only the two L vertices of the diagonal tip differ:
| Pixel size | Outer tip (x,y) | Inner tip (x,y) |
| --- | --- | --- |
| 16 | 26.12132034, 9.63603897 | 21.87867966, 13.87867966 |
| 20 | 26.54558441, 10.06030304 | 22.30294373, 14.30294373 |
| >=24 (verified 24,32,40,48,64,256) | 26.82842712, 10.34314575 | 22.58578644, 14.58578644 |

Equivalent tip translation along diagonal: (-delta,-delta), delta approximately sqrt(0.5) at 16, 0.28284271 at 20, zero at >=24. Use exact source coordinates initially; intermediate/new DPI sizes require explicit deterministic policy and visual validation, not arbitrary interpolation claimed approved. One geometry function, two transformed instances, fixed fills, optional lower-half opacity. Translate SVG A commands to circular arcs or equivalent cubic Bezier segments with correct sweep/direction; verify transform order, fill closure, gaps and alpha. No general SVG engine needed. GDI+ System.Drawing.Drawing2D.GraphicsPath is an existing Framework-compatible first candidate, not an accepted rendering implementation yet.

## Existing motion and semantic contract

| Semantic state | Upper / lower |
| --- | --- |
| offline / unknown | gray / gray |
| connecting/reconnecting | orange / green, swap |
| auth pending | orange / gray, swap |
| ready | orange / green |
| working | orange / purple, lower opacity pulse |
| fault | red / red |

Exact palette orange #D96528, gray #818181, green #3AAE70, purple #7B5FA2, red #DC5555. Current RdcOwnerTrayVisual uses Stopwatch phase and 40ms WinForms timer; chooses from 49 cached Icons loaded at startup using SystemInformation.SmallIconSize, holds backing MemoryStreams, no per-tick Bitmap/HICON allocation. Frame selection already time-based, not frame counter. RdcOwnerTrayPhaseGate completes full current animation cycle before switching to latest state; tooltip and IPC remain immediate. Connecting/auth 1600ms: A 680, mix25/50/75 each 40, B 680, mix75/50/25 each 40. Working 1800ms: 36 phases at 50ms. Owner-approved source says ease-in-out, alpha 45–100%. A cosine curve alpha(t)=0.725+0.275*cos(2*pi*t/1800) is a candidate, not exact proof: sampled max alpha of lower purple interior in local 64px PNG sequence is 255,255,252,248,241,233,223,211,198,185,172,159,147,137,129,123,118,116,115,116,118,123,129,137,147,159,172,185,198,211,223,233,241,248,252,255. Verify against embedded approved ICO rasters and actual compositing/rounding at implementation; preserve exact timing/phase schedule and static fallbacks first. Linear RGB interpolation at 25/50/75% is a candidate to validate, not assume exact rounding. Do not silently introduce smoother/different timing, more wakeups or phase reset on tooltip/language changes.

Current source and tests override older DES-002 README/manifest wording: Ready + working OR hold => working; quiet live owned unconfirmed display uses existing DisplaySemantic, while underlying technical Ready stays revoked. Fault/other states take precedence per current code. Preserve reconciled actual behavior, not obsolete asset note saying hold returns Ready. R02 may change power-boundary presentation: consume its authoritative snapshot, not implement independent readiness. Current reduced-motion SPI_GETCLIENTAREAANIMATION query every five seconds, static fallback if unavailable. Preserve or improve measured idle wakeups only with bounded design; no new animation timers if existing one suffices.

## Proposed bounded architecture (not yet implemented)

1. Pure geometry + palette + phase parameters: Render(sizePx, semantic, elapsedMs, motion). Keep existing phase gate/semantic mapping/tooltip outside renderer. No provider, Remote actions, new IPC, dependency or GPU/DirectX migration. Render transparent ARGB raster directly for target size, not scale a 16px bitmap; test pixel snapping/supersampling and premultiplied-alpha composition against approved reference.
2. Prefer precompute/lazy cache only finite approved phases for active DPI or a bounded active-size cache. Cache key size/geometry variant/state/quantized phase; unchanged icon not reassigned. Generate on initialization or controlled DPI change, not allocate a bitmap/handle on every timer tick. Compare CPU, elapsed render cost, private bytes, GDI/USER handles and idle wakeups to current already-cached baseline. Smaller distribution is plausible but performance improvement is NOT established. No per-frame SVG parse, disk I/O or unbounded cache. Explicitly own and dispose GraphicsPath/Matrix/Brush/Bitmap/Graphics and Icon; if using Bitmap.GetHicon, clone or otherwise define ownership before DestroyIcon of original handle (Icon.FromHandle does not transfer native ownership). Swap new valid icon into NotifyIcon before disposing previous cache. Handle creation failures without altering Remote or leaving shell with invalid handle. Retain attested old bundle as comparison and initial fallback until measured parity and owner acceptance; exact fallback retention/removal is an explicit release decision.
3. DPI: evaluate actual notification-area target DPI via supported shell icon rectangle/monitor APIs and GetSystemMetricsForDpi (availability fallback SystemInformation.SmallIconSize). Existing DPI captured once at loading; avoid treating main GUI monitor as necessarily tray monitor. Evaluate taskbar moves, overflow, Explorer restart, DPI and display changes in native guest/physical session; no system-wide DPI-awareness change or parallel shell icon. For arbitrary sizes choose bounded validated size policy. Preserve static main application icon, taskbar, Start menu, shortcuts and installer brand in initial R07. Separate later offline multi-resolution ICO generation from verified main SVG only if exact visual/installer parity accepted; no native SVG taskbar assumption.
4. Taskbar attention is separate from tray animation. Existing OpenOwned already uses FlashWindowEx(FLASHW_TRAY,count=3,timeout=0) if user-requested focus is denied. Reuse safe owned authenticated main HWND selector + process identity validation; never flash foreign or hidden non-taskbar GUI, open GUI automatically or steal focus. Proposed bounded incident attention for R05-approved actionable state only, same dedup/incident lifecycle as notifications, no routine working/reconnect/sleep flash. Respect Windows motion/accessibility; stop/cancel when resolved/acknowledged or HWND invalid (validate FLASHW_STOP need), avoid repetition on reopen or ticks. Preserve existing foreground-denial behavior separately; do not combine duplicate flash bursts. If GUI closed, use R05 notification policy, no taskbar flash. Exact count, priority, acknowledgment and interaction with notifications toggle need Architect/owner disposition; no new visual policy silently approved.

## Verification and release

- Source attestation: canonical local SVG and small variants hash and compare against approved ICO/manifest; extract exact PNGs from ICO as oracle (343 rasters). Differential per size/state/phase: alpha silhouette/transparent gaps, extent/center, solid palette, opacity, edge difference and actual-size screenshots on light/dark tray. Agree numeric tolerance before acceptance, no arbitrary visual PASS. Retain original files and generator for reproducibility. Compare static brand separately if changed.
- Isolated pure geometry and phase tests: transform/radii/tip, exact timing boundaries, skipped ticks, latest-state coalescing, hold/quiet semantics, fault, language/quota without reset, reduced motion at startup and transition, size change during animation, sleep/resume using injected phase time; no live power event.
- Resource/performance: identical fixed workloads for old/new renderer (cold start, 500-frame baseline, extended 10000+ phase/tick cycles, size toggles, reduced motion, steady idle, create/dispose, failed allocation). Record per-process CPU, wall-time, peak/steady private bytes, GDI/USER handle delta, cache count, allocations/GC, package bytes. Use current Test-V16TrayV04Visual (includes 500-frame GDI bound <=5), test asset corruption/fallback, real source/profile check. Existing tray visual fixture is not explicitly found by name in fixed Invoke-RdcTests.ps1 plan; verify invocation and register revised dedicated suite in Fast/Full as appropriate. Do not claim existing Full includes it without evidence. Preserve packaging integrity, release artifact source allowlists and manifest checks in build-rc1-full.ps1, build-v16-public-source.ps1, build-v16-release-review.ps1, Read-RdcPublicArtifactIntegrity and Rc1OsFixtureProof; changes/removal of bundle must be coordinated with exact-byte Release qualification and public source staging.
- Attention fixtures: fake sink and verified isolated test HWND; one incident, repeated ticks, R05 preference, resolution, stale PID/HWND, foreign/same-caption modal, hidden/closed GUI, reduced motion, explicit user activation fallback; no foreground theft, new GUI, process control or authorization. No production notifications generated during preparation.
- Actual guest/owner acceptance: Windows 10/11 as available, 100/125/150/200% and other supported DPI, physical tray/overflow/taskbar move, theme, reduced motion, Explorer lifecycle in disposable guest only, Setup/Portable, visual comparison side-by-side at real size, bounded attention with GUI visible/minimized vs absent; resource measurements, independent review and explicit owner visual acceptance before any old asset removal. Physical sleep session separate R02 plan. No runtime tests, performance claims or actual delivery PASS in preparation.

## References

Microsoft Learn: [Notification area](https://learn.microsoft.com/en-us/windows/win32/shell/notification-area), [About icons](https://learn.microsoft.com/en-us/windows/win32/menurc/about-icons), [GetSystemMetricsForDpi](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getsystemmetricsfordpi), [Icon.FromHandle](https://learn.microsoft.com/en-us/dotnet/api/system.drawing.icon.fromhandle?view=netframework-4.8.1), [Client area animation parameter](https://learn.microsoft.com/en-us/windows/win32/winauto/client-area-animation), [FlashWindowEx](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-flashwindowex). Use current Windows motion/accessibility guidance at implementation; accepted visual timing is the starting contract, not redesigned motion.

Preparation completed, implementation not started. Decisions proposed (GDI+, bounded cache, fallback strategy, attention policy) await implementation/approval. Public 1.6.1 and rollback untouched.

## 2026-12-06 — Programmer 13 — isolated procedural raster/cache checkpoint

Owner confirmed R05 GO and authorized NEXT-R07. GitHub development was still 77dce47d7b2301dcca783ba443b7445e47af910d (review, not source integration). Created an isolated feature/next-r07-tray-graphics worktree; provisional merge 86894883819924f50f73b7558b70ec6f6ddf09cf of that development and exact reviewed R05 a3f32eb40d93dbd6cff99d50b7158406a6c258ab was conflict-free, only BOARD/PROJECT_CONTEXT/R05 preparation differed from the reviewed product. No shared development integration is asserted or performed; reconcile with eventual authorized R05 merge before R07 integration. Other worktrees untouched. AI DevBook main@e74d9d325cd1bd39f248c66f54a309441c47eafe SOFTWARE development/interaction modules applied.

Candidate b0b06b4ec144f23fdf9a60e49a9f5f863eaa2d16, tree a1fd23f33a7d62117a63b6efb439a0d23a9a1286. RdcOwnerTrayProcedural and RdcOwnerTrayProceduralCache are present but NOT selected by production tray. Existing phase gate, semantics, tooltip, timer, bundle/attestation, R05 decisions, Host/provider and installer unchanged. Exact 16/20/32 source SVGs copied to docs/dev/design/R07-SVG-Reference (hashes asserted in test; files have no line endings). GDI+ circular arcs, size-specific tip coordinates, 4x bounded raster then premultiplied area averaging, half-away-from-zero blend validated against original solid pixels, sampled 36 approved pulse alpha values. Seven approved sizes only; unsupported sizes rejected pending DPI policy. One cache per size, precomputed 49 existing frame keys, native Bitmap.GetHicon -> borrowed Icon.FromHandle -> owned independent clone, DestroyIcon original in finally; bounded borrowing, idempotent disposal. Initial single-PNG ICO cache loaded handles but ToBitmap failed (ArgumentOutOfRangeException); replaced with native clone; actual 64px native Icon retains minimum pulse alpha 115. No runtime SVG/PNG file IO, new timer, or per-lookup raster allocation. Native failure injection and full production swap/disposal remain to be tested.

Differential measured all 343 exact embedded PNGs (49 ICO SHA256 and original manifest attested; 3 SVG hashes). No parity threshold assumed. Mean absolute alpha error (0..255), direct -> 4x, worst frame white-background channel MAE, min alpha>=128 silhouette IoU:
| px | direct | 4x | max white MAE | min IoU |
| --- | --- | --- | --- | --- |
| 16 | 8.065 | 1.876 | 1.172 | 0.9608 |
| 20 | 6.646 | 1.549 | 0.993 | 0.8971 |
| 24 | 5.047 | 1.468 | 0.911 | 0.9431 |
| 32 | 4.446 | 1.075 | 0.637 | 0.9837 |
| 40 | 3.187 | 0.816 | 0.511 | 0.9739 |
| 48 | 2.660 | 0.709 | 0.443 | 0.9634 |
| 64 | 2.086 | 0.524 | 0.329 | 0.9889 |

All shared fully opaque colors match across the 343 rasters, 36 pulse center alpha samples at 64px match. Edges not byte-identical; 20px minimum IoU requires visual review. Numeric characterization is not owner visual approval. Full test cache 10,000 lookups in 48ms, same object identity, GDI 156->156, USER 58->58; 11 size-specific lifetimes GDI 9->9, USER 9->9, private bytes 82239488->85098496 (process-wide allocator/JIT/noise, not leak-free memory proof). Per-cache creation 10..37ms measured in test. Preliminary 3-run medians (PowerShell per-frame old wrapper versus compiled new cache; NOT apples-to-apples performance proof) old/new ms: 16=20.48/12.75, 20=20.69/14.67, 24=16.05/14.24, 64=19.18/29.36. Real Host CPU, cold start, steady memory/idle wakeups and shell rendering remain NOT CHECKED.

Clean Full 60/60 suites, 2032/2032 checks, zero failures/not checked, exit 0; run 70c0257897624441b9a50a07090e87a3, summary SHA256 F8DD728CFDABAC72C61A65E8CBB58666671502714B912DC1E4DC0ADF4BE25696, PreserveEvidence, retention PASS. Focused R07 99/99, 3.41s; mandatory Fast/Full/Release counts 11/60/65, fixed gates and synthetic tests updated. Build gates 26/26, runner selftest 108/108, synthetic Release runner 14/14 and original standalone tray visual 92/92 PASS (500 frames GDI 151->151, original corrupted bundle denied). Full completed in 76.61s process wall time. No exact package Release run or public publication.

Next: actual-size light/dark visual comparison at 16/20/24/32+, owner tolerance/acceptance; safe active-size cache swap/fallback and actual notification-area DPI discovery (not GUI monitor); verify old bundle/timing and native shell in disposable guest, measure old/new equivalent workloads. Attention must use the single existing R05 incident decision (no duplicate Observe): evaluate authenticated owned taskbar HWND and foreground/minimized state, no automatic open/focus or routine animation. Propose bounded three flashes for actionable incident only and shared preference/no replay, preserving explicit OpenGui fallback; exact routing, acknowledgment/cancellation and preference coupling require disposition, not activated in this checkpoint. Microsoft Windows Motion https://learn.microsoft.com/en-us/windows/apps/design/motion/ ; Fluent 2 https://fluent2.microsoft.design/motion/ ; Win32 window management https://learn.microsoft.com/en-us/windows/win32/uxguide/win-window-mgt ; Icon.FromHandle https://learn.microsoft.com/en-us/dotnet/api/system.drawing.icon.fromhandle?view=netframework-4.8.1 consulted. No real Remote, installed product, power, GUI or public refs altered.
