# NEXT-R09 — Remaining routes and first verified cleanup
2026-11-29, Programmer 8. Engineering baseline d9b3539bac262ac6f426f5e5fcc3c086878917ce. Changes only on feature/next-r09-test-runner and detached STARMER QA worktree, planning evidence on development. No product changes or release qualification.

## Remaining top-level inventory review (source triage, not execution)
The inventory and earlier deep-audit documents remain the baseline. Remaining unmentioned rows reviewed at source/dependency level as follows; no implication every nested helper is qualified.

| Suite/group | Disposition and required contract |
| --- | --- |
| Arch016P0ANegative, Arch016P0Lifecycle, Arch016P1Matrix, Arch016P2Lifecycle, P2BoundaryGuards, P2VisibleWindow | Historical prototypes, actual disposable WinForms/pipe/process tests, old failure/partial/unchecked semantics; retain as a group until current Host/GUI ownership, ACL failure, cleanup, duplicate, no-GUI heartbeat and close/reopen coverage mapped. Do not run on live desktop. |
| RemoteClassifierParity | Historical before/after trace equality, depends on preserved baseline; referenced by P1/P2 and equivalence evidence. Archive only with dependent prototype group, not individually. |
| ProcessOwnershipCharacterization, RemoteCharacterization, RemoteLineClassifier | Old single-process AST characterization/pure classifier. Compare current Host/observer semantics including ownership, stale proof, malformed/tool payload, not assume equivalent by name. Retain unique negative cases; old auto-reconnect behavior not current policy. |
| NpxRecovery | Old GUI cache cleanup against synthetic root; check current active managed runtime route before archival; preserve path confinement and refusal of unrelated cache deletion. |
| UiLifecycle, WindowLifecycleCharacterization | Old UI operation/close and singleton fakes; current GUI hides/closes independently of Host, old behavior assertions not current policy; transfer async/duplicate/foreign refusal and intentional-exit safeguards where applicable. |
| UpdateNoticeClick, UpdateNoticeVersionRefresh | Old flat updater/manifest mocks; transfer manual action and stale/new/same/current offer semantics into current Full Host update tests. |
| V160PortablePrerequisites.cs | KEEP synthetic runtime classification, portable intent, malformed path and consent boundaries; standalone compile/run qualification. |
| V160QuotaRefreshPolicy.cs | KEEP fake clock and identity/cooldown/worker overlap/cache/opt-out, no real OAuth; standalone compile qualification. |
| V161FailedSessionReport.cs | KEEP failed-report publication, byte preservation, bounded tail, locked/foreign destinations, interrupted cleanup. |
| V16ShortcutStaging.cs | KEEP ShellLink bytes and transactional rollback/foreign preservation; real synthetic HKCU/COM needs isolated OS; historical RC1 description not release identity. |
| V16AppIconV04 | KEEP actual approved app asset/compiled EXE integrity and required builder gate; update old flat manifest expectation only after current payload evidence, R07 may replace asset internals. |
| V16FullOriginalStartupHeader | KEEP parser allowlist/privacy, relevant marker transforms and immutable input; exact 0.2.52 header/color historical. |
| V16ManualSetupPrompt, V16ManualSetupUpgrade | Old/private Setup assumptions mixed with important current policy (explicit consent, verified idle handoff, no active/unknown replacement); current exact artifact and isolated OS review, not old private fixture PASS as current release proof. |
| V16OwnerAccountSwitchDialog | KEEP capability and explicit yes/no, no unexpected Remote; mocked process and dialog fixtures review; merge with localization/confirmation. |
| V16OwnerBannerInset | Historical two-column/2px art adjustment; actual Form.Show. Preserve immutable source and nonclipping; archive exact offset after replacement verified. |
| V16OwnerQuotaFooter | KEEP account isolation, freshness, unknown vs zero, validated numeric projection, synthetic cache. |
| V16OwnerUpdateDemo | Historical RC1 preview route; retain actual idle/preview/action-disabled semantics only as applicable, replace current offer geometry coverage. |
| V16PortableDoubleClick | Private package executable, fake event/Host, optional system Desktop; HOLD exact public Portable isolated execution and no live Desktop use. |
| V16PortableOneDrivePath | Real read-only Desktop path + temporary junction; HOLD isolated OS, retain path/Unicode/reparse safety. |
| V16ProductHostGuiSource | Current compile/static checks mixed with historical stage fixture; preserve actual Host/GUI source compile and ownership/IPC guards, separate old noninstallable fixture expectations. |
| V16ReleaseReviewArtifact | Historical exact review archive/checker invocation; transfer ZIP path/duplicate/hash/refusal to current public artifacts; no arbitrary binary execution. |
| ButtonPaint | Offscreen Form.Show, isolated desktop; preserve complete painting/hit bounds, not old exact visual baseline. |
| V16DividerPalette / V16OwnerVersionTextUp1Pixel / V16OwnerStatusCapsule | Prior audit confirmed historical RGB/source, exact 1px and historical capsule comparisons; first two handled below, capsule pending replacement. |

## Helper dependencies and execution boundaries
- Check-V16OwnerI18nBindingCoverage.py is read-only resource/source coverage candidate; central locale parity; no new dependency installation. Import-V16OwnerModalButtonType.ps1 compiles exact modal types only.
- Invoke-Rc1DummyRemoteTreeTrial.ps1 and Rc1DummyRemoteActor.ps1, Invoke-Rc1OwnerOsSmoke.ps1 and Remove-Rc1OsSmokeFixture.ps1 depend on Rc1OsFixtureProof.ps1; preserve ownership proof, fresh GUID path, no forced kill, no broad cleanup, prior approvals not a blanket authorization to execute now. Removal helper requires explicit Execute. Review actual complete helper code before scheduling.
- Rc1HistoricalArtifactFixtures.ps1 is used by G0/G4 and ProductHostGuiSource: do not remove until callers separated. Historical release review checker/durable stage helper retain until equivalent current negative cases.
- P0/P1/P2 prototypes and P3 user demo, Set-P2DemoBuild, Remove-P2DemoFiles, Start-InteractiveP2 and nested scripts/ZIP are linked historical fixture group. No demo execution or deletion here; nested full dependency and unique behavior review pending.
- Sandbox-V16I18nGuest still invokes old OwnerRealUpdateNotice and tray/dialog suites; Sandbox-V16I18nInteractive starts real GUI FAKE_ONLY. Sandbox-V16ReleaseVisualGuest calls historical installer classes, Sandbox-V16ReleaseReviewGuest runs checker. Retain offline/read-only Input + sole writable Output and review before current release qualification; not current package coverage.
- Legacy Invoke-V16Rc1SafeRegression still mixes old and current tests, interactive and OS-specific routes. Only one reference updated below; do not invoke entire list or call Full qualified.

## First bounded cleanup — implemented and checked
GitHub branch feature/next-r09-test-runner:
- 8940873 (identity, exact tested blob 46ad6e3f103c24aeb5dc87d5574e7d722744d960): replace stale literal English source check with three current localized safe-value/placeholder binding checks and both locale catalogs' nonempty distinct labels. Retain parser negatives, owned identity, IPC/revision and footer guards. 20 PASS. Static binding/catalog evidence, not actual UI render.
- 44fc4cb (notices, blob eb402c0f98542ecff4f420116def76b311ebabc3): current declared latest channel matches managed launch, separate distribution and numeric builder notice staging, retain MIT/attribution/terms. 6 PASS; exact public package inclusion still requires Release test.
- 5821e81 (divider, blob 79f4cb741b3092a234462fb19854840aa61bc59e): reduce historical comparison 34 to 7 assertions, actual source-extracted warning/fault software/GPU base-color parity and 3:1 contrast against accepted reference background, syntax. Removes immutable Git history/source/RGB baseline assertions; not actual GPU output or shader reproducibility. Existing software fallback 38 assertions remains unchanged.
- a755409 (new Test-V16UpdateNoticeGeometry.ps1, blob 29ef6f7835f7c21a7f40d8fb18a350d46ff7f702): actual hidden renderer OnPaint, natural reference text ink extent, ordinary/long versions, idle/expanded bounds, no clipped/overlapping version and action, preview and idle not actionable. No actual updater/GUI. 21 PASS. Current geometry seam uses 25px footer and arrow crop offset; no historical exact-pixel baseline; not physical DPI/mid-animation proof.
- Two deliberate synthetic mutations of copied update-notice source (version drawn below surface, ButtonReady always true) both caught with exit 1. GUID fixture removed. No production source modified.
- 64670ba (legacy runner reference, blob 6ed0f6deda3fe456502153324c622f7dafb5a9e5): swap historical one-pixel script for new geometry. Verified no remaining literal reference in tracked Tests/Scripts/.github working tree, old blob matched baseline.
- 6d57611 deletes Test-V16OwnerVersionTextUp1Pixel.ps1 (169 lines) from R09 branch and exact isolated QA copy. Original blob 50a345b48295c49302ae323fb27ebede84b8274a retained in Git history; replacement 81 lines. No broad deletion, other historical candidates retained.

Actual aggregate AuditCleanup run 444979a7363048cab69c00f8dc3df690, harness SHA256 03D632B5400F42327938B251BFCB986CC0805F970823AD9905D3683DCEB853CE, 5/5 suites 92/92 assertions, 3.15s, exit 0. Both harness and legacy runner parse 0 errors. QA harness Scripts/Invoke-RdcAuditCleanup-20261129.ps1 retained locally, reports in system Temp/RdcRelayTestRunner/run ID. Detached baseline dirty with exact new files, not a clean release commit. Initial identity edit had syntax corruption from JS replacement interpolation, corrected and exact tested blob confirmed before commit; initial aggregate parse overlapped unfinished write, rerun after confirmed completion passed. No actual OS/GPU or product process/registry/network changes. No official profile changes.

## Next
Complete unique-case mapping and helper review for remaining historical groups. Consolidate localization, journal/layout and palette checks without changing product behavior. Add explicit reviewed full-plan manifest with statuses, self-tests and exact source gates; avoid pretending a subset is Full. Release remains NOT CHECKED pending exact artifact/isolated OS/manual gates. Do not delete old bridge/setup/prototype families before their remaining unique negative controls and dependencies are mapped.
