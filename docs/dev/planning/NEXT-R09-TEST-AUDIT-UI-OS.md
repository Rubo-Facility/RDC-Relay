# NEXT-R09 — Deep audit: UI, rendering and OS fixture routing

2026-11-29, Programmer 8. Exact engineering baseline d9b3539bac262ac6f426f5e5fcc3c086878917ce. Companion to the inventory and security/release audit. Partial deep audit; not Full/Release qualification. No product changes or test removal.

## Executed isolated source/hidden-control suites

STARMER detached QA worktree; two fixed-list, QA-only harnesses derived from the current runner, both AST parse zero errors. No real application GUI, Remote, auth/network, actual installer, global mouse/keyboard input or registry modification. Hidden native WinForms controls and local disposable preference fixtures were used. Head dirty due to QA scripts. Logs and reports in system Temp/RdcRelayTestRunner/<run ID>.

- AuditUi 5a1fc4f674714730a7bf73b532db2778; harness SHA256 D401E59980B0DEB606306AB64C706EDFB5EAB9365EF955942C03359587EB3C62; 12/12 suites, 418 reported assertions, 8.61s, exit 0.
- AuditUiPaint 714cc0a37f614c57946a5dff1bde729c; harness SHA256 99D36F4981804D19561F9DED90368B71E09CECD6D82B54FAEE9EF911F6FD3E7B; 9/9 suites, 276 reported assertions, 6.72s, exit 0.
- Combined 21/21 suites, 694 assertions, 15.33s summed runner time; not a count of independent requirements or UI coverage. Harnesses retained locally as Scripts/Invoke-RdcAuditUi-20261129.ps1 and Scripts/Invoke-RdcAuditUiPaint-20261129.ps1. No official profile changed.

| Suite (Test- prefix and .ps1 omitted) | Assertions | Contract and proposed disposition |
| --- | ---: | --- |
| V16OwnerHeaderStatusRu | 117 | KEEP status/detail mapping, fault precedence, activity during waiting, privacy, bilingual state transitions. Table-drive by semantic scenario/locale; separate rendering constants. Do not reduce unique state matrix just to lower count. |
| V16OwnerAccountFooterLanguage | 13 | KEEP unknown/known account rendering, locale switching without changing identity, historical journal immutability. Merge locale catalog parity into central resource test. |
| V16OwnerFallbackLanguage | 28 | KEEP sanitized fallback/localized labels, preserve actual upstream text, rerender on locale change. Drop fixed historical minimum catalog size when required-key parity/reference checks replace it. |
| V16OwnerJournalLanguage | 37 | KEEP both language outputs, receipt timestamp, status-write failure distinction, private payload exclusion and toast/journal presentation. Combine formatter cases with CompactJournal. |
| V16OwnerLanguage | 25 | KEEP atomic preference, unsupported/malformed fallback, no leaked temp, catalog parity and binding; centralize catalog validation. |
| V16OwnerRemainingLanguage | 47 | KEEP required translated keys and safety text, merge key presence/parity with central catalog validation; test current action/status projection, not exact code snippets. |
| V16OwnerCompactJournal | 29 | KEEP sequence/gutter readability, paired/unpaired semantics and sanitized subject; combine common format checks with JournalLanguage, remove duplicate RGB/text-source assertion only if replacement covers it. |
| V16OwnerAdaptiveJournal | 17 | KEEP retained/visible event bounds, resize, deferred redraw during drag/freeze, release refresh. Merge shared sizing/row capacity cases with JournalBottomGap and minimum tests; no STARMER-specific pitch as cross-device requirement. |
| V16ActivityPaneMinimum | 18 | KEEP text panes complete, clamped divider, measured font pitch, minimum geometry; merge overlapping WindowMinimum cases, replace exact machine-dependent 93/137/401px expectations with measured bounds. |
| V16OwnerWindowMinimumContract | 13 | KEEP actual minimum window and nonclipping both panes, divider, scrollbar and resize; consolidate shared fixtures with ActivityPaneMinimum/HeaderViewport. |
| V160HeaderViewport | 36 | KEEP combined banner/text scrolling, bounds, collapse, clamp, scale/aspect ratio. Synthetic dimensions/DPI inputs do not prove actual monitor transition. |
| V16GpuSoftwareFallback | 38 | KEEP state mapping, recovery/fault precedence, fallback gates, high contrast, full-width paint and drag usability. Separate aesthetic RGB/gloss from behavior; R07 may change graphics implementation. |
| V16OwnerDialogLanguage | 26 | KEEP RU/EN captions, safe defaults/cancel/yes semantics and text fit; combine with confirmation factory tests, not live modal loop. |
| V16QuotaMenuCheckbox | 14 | KEEP visual distinguishability and one-toggle behavior; remove historical exact RGB/glyph pixel count only when contrast, bounds and checked semantics protected. |
| V16OwnerEmojiFont | 27 | KEEP Unicode text preservation and glyph rendering; check no surrounding style corruption, not immutable chosen font families/colors unless essential. |
| V160StartupGlyphs | 18 | KEEP recognized marker transforms, idempotence, unknown preservation; separate styling/font/color baselines from behavior. |
| V160Wordmark | 37 | KEEP asset integrity/aspect, bounded layout and partial art suppression without ordinary text loss; replace five fixed DPI asset count on R07 only after procedural/vector equivalence. |
| V160ScrollbarCapsule | 90 | KEEP track/thumb bounds, minimum/end mapping, horizontal/vertical behavior, decorative vs interactive semantics; reduce duplicate sizes/rounding/palette checks through table-driven edge/boundary cases. Not 90 independent features. |
| V16OwnerJournalBottomGap | 7 | KEEP readable nonclipped rows and measured viewport gap; merge capacity with AdaptiveJournal/ActivityPaneMinimum. Exact 15px on STARMER is not cross-DPI contract. |
| V16BannerUptimeContract | 14 | KEEP correct Host birth/uptime source and safe banner/identity projection; visual exact color/style compatibility is secondary, may be covered by renderer tests. |
| V16OwnerMenuVisual | 43 | KEEP consistency, readable geometry, region/hit bounds and separators, avoid exact duplicate implementation strings, padding and historical palette assertions. |

## Remaining inspected UI suites — execution route

| Suite | Findings / proposed disposition |
| --- | --- |
| V16OwnerHelpFooterLayout | Calls Form.Show and loads update-notice module; actual offscreen native window. Preserve Help click bounds/nonoverlap, review historical 7px/24px constants; interactive fixture route only. |
| V16OwnerHelpJournalRoute | Actual Form.Show, native message simulation, journal dialog/menu and synthetic save. Keep click-once/focus, safe journal save/select/copy route; review external/clipboard side effects before isolated execution. R01 changes Help requirements, not yet implement. |
| V16OwnerUpdateWidth | Form.Show, actual layout and measured notice; keep no overlap, action hit bounds, no false preview; historical exact 115/295px not durable. Isolated desktop. |
| V16OwnerTrayMenu | Real ShowDialog and timer-driven click; preserve capability/confirmation, toggle callbacks and localized text. Do not schedule automatically in current live desktop; R05/R07 update required behavior later. |
| V16OwnerModalVisualStyle | Opens native modal dialog and offscreen form; pixel-for-pixel chrome and corner grip comparisons are archive/merge candidates, preserve resize/cursor/safe dismissal. |
| V16GpuModalOcclusion | Opens owner/nested modal and cover windows; important GPU pause/occlusion/resume contract. Keep isolated GPU-capable desktop, no claim actual GPU motion passed. |
| V16HeaderDepth | Shows fixture, exact shadow radius/face pixels; historical aesthetic A/B candidate. Preserve bounds and no clipping. |
| V16MenuInteraction | Opens/activates form and native popup; keep click-once, popup persistence, keyboard and toggle semantics; remove historical 1/2/3px image growth assertions when bounds and visual acceptance remain. |
| V16ModalDepth | Form.Show; visual shadow clearance and historical fade; fold essential no-clipping into dialog geometry tests. |
| V16OwnerSandboxVisual | Visual capture only, not assertion of correct dialog behavior. Retain manual screenshot aid if still useful; use fresh unique output root, not shared default path. |
| V16ReleaseInstallerSandboxVisual | Prepares older installer dialog classes; compare to current Setup before preserving, do not treat screenshots as install qualification. |
| V16OwnerEmojiPalette | Semantic mapping plus exact Owner/legacy colors and RichEdit overlays; retain meaningful state distinction, merge glyph/style cases; review extracted palette script before execution. |
| V16AccountButtonCentering | Actual offscreen paint, old exact 12px glyph and pixel comparison; retain group alignment/hit and text fit, replace historical comparison. |
| V16LowerActivityRail | Owner.Show; retain decorative noninteractive lower vs usable upper rail, remove exact color/pixel assertions and merge with scrollbar contracts; isolated UI. |
| V16OwnerStopHelpDialogs | Fake STOP/RECONNECT capability and yes/no queue, plus current Help descriptive text; keep safety cases, replace Help text when R01 removes it. Review remaining extracted click fixtures before execution. |
| V16OwnerUpdateNoticeLanguage | Fake controls but exact RC1-only disabled automatic installation wording; compare current Full Host notice, retain locale-only repaint and accessible labels. |
| V16TrayV04Visual | 49 cached frames, bundle SHA, DPI assets, timing, semantic animation gate; preserve accepted asset integrity and state semantics today. R07 replaces frame-specific contract after owner acceptance, not before. Review invisible NotifyIcon lifetime and actual Shell registration before automatic scheduling. |
| V160BannerDpi.cs / V160MonitorGeometry.cs | Native/standalone UI geometry fixtures; compile exact production class, use explicit isolated interactive mixed-DPI environment. Not covered by the two source runs. |

## Current OS-process and registry tests: source triage, not run

| Suite | Valuable behavior / gate |
| --- | --- |
| V16ManagedGuiTicketOs | Actual GUI attach and named-pipe auth, WMI inspection, cleanup/exit. Requires attested private fixture and separate authorized QA desktop; no product GUI/Remote on STARMER. |
| V16OwnedJobStop | Synthetic cmd executable + private Job, refusal of unexpected args/identity, duplicate and verified termination. Keep; inspect actual child command/ownership and cleanup, qualify on isolated OS. |
| V16HostCapturedSessions | Synthetic npx.cmd through actual Host methods, captured stdout/stderr, acceptance/failed session/stop. Keep; no normal Host construction; verify all injected paths and owned Job lifetime before run. |
| V16OwnedCapturedLog | Fake child, actual Job/pipe/pump byte preservation and bounded queue. Keep distinct integration coverage, not duplicate pure log-part tests. |
| V160OwnedChildPath | Fake runtime/helper with spaces/Unicode, inherited PATH unchanged, logout arguments confined to synthetic executable. Keep isolated process fixture, verify exact executable provenance. |
| V16IdleHostHandoff | Job, GUID-root derived mutex/events, cooperative handoff and no-force failure. Keep isolated OS, no shared actual product mutex. |
| V16OwnerAccountSwitch | Fake logout Job and exact args/exit/capability gating. Keep, no actual credentials/account/logout; isolate owned child. |
| V16R2ReadinessProof | Inert owned Job and fake log, evidence/lease/activity sequencing, optional packaged DLL; keep current critical regressions, no live transport claim. |
| V16WindowsAutostart | Real random HKCU test key, dispatcher and preference. Keep isolated OS registry; no actual Run key/Explorer startup modification. |
| V16TrayGuiActivation | Hidden synthetic-title form, PID window identity, native attention/foreground code, grace and generation; review actual call side effects and isolate desktop. R07 reuse attention semantics, not assume new taskbar effects implemented. |

All above OS checks are HOLD for automatic scheduling until actual helper and safety review. No new OS process tree, registry or real GPU test was executed for this audit.

## Proposed consolidation (not implemented)

1. Shared source/contract fixtures for state/locale projection; validate every referenced translation key in both catalogs, no fixed total-key counts; retain actual translated meaning and fallback/identity/privacy cases.
2. Shared journal/viewport test fixture: formatting, Unicode, retention, scroll/clamp and measured minimum; data-driven variants and no absolute STARMER font pitch as cross-device contract.
3. Shared rendering/interaction fixture: semantic palette/high contrast, nonoverlap, usable hit targets, focus/cancel/keyboard, state-to-visual mapping; keep only necessary asset integrity and bounded geometric assertions. Distinguish interactive UIA and real GPU/DPI from hidden-control paint.
4. Move one-off exact pixel/RGB/baseline proofs out of routine gate after replacement and owner-approved design remains protected; preserve history. No wholesale removal by counts or Legacy names.
5. Remaining work: finish assertion/dependency review of not-yet-audited suites and nested helper/fixture call graph; normalize stale outcome contracts, establish replacement coverage before archive/delete, qualify Full and exact-artifact Release. Need explicit coverage for keyboard/focus/accessibility, mixed physical DPI, high contrast/reduced motion and long-run CPU/memory/GDI handles; current scan does not prove absent coverage. No manual/GPU/OS qualification claims.
