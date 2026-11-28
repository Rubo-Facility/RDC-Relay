# NEXT-R09 test inventory — baseline triage

2026-11-28, Programmer 8. Exact tracked baseline d9b3539bac262ac6f426f5e5fcc3c086878917ce. Actual STARMER read-only scan: 141 top-level Test-* files (133 PS1, 8 C#). All 133 PS1 parsed without syntax errors. Legacy runner lists 87 of 133 PS1. This is a **first-pass routing register**, NOT a completed safety audit, coverage proof or permission to execute. It does not include helper scripts, nested prototypes/demos, or the new R09 self-test. No changes/deletions to existing tests.

## Routing

F = existing Fast baseline (5); C = next core behavioral/stream tranche (8); Q = remaining source/fixture candidates requiring individual inspection (73); O = OS/process/registry/installer fixture review before execution (15); A = artifact-specific checks (8); M = interactive UI/visual environment review (8); H = historical/prototype/retired migration review, retain until unique coverage confirmed (10); V = change-specific visual/baseline or demo contract review, split functional assertions before pruning (7); S = standalone C# fixture / compilation entrypoint review (7). Routing is conservative and provisional; some Q/S suites also need OS or artifact gates. Old=listed in Invoke-V16Rc1SafeRegression. Flags are literal source matches only: U UI calls, R registry, P processes, N networking, G Git history operations; neither presence nor absence proves safety. Completion strings are extracted candidates, not validated contracts; parameters may be optional or required.

| File | Old | Route | Flags | Marker candidate(s) | Parameters |
| --- | --- | --- | --- | --- | --- |
| Test-Arch016P0ANegative.ps1 | N | H | P | — | — |
| Test-Arch016P0Lifecycle.ps1 | N | H | P | — | — |
| Test-Arch016P1Matrix.ps1 | N | H | P | EXTRA_PASS | InjectFailureAtGui |
| Test-Arch016P2Lifecycle.ps1 | N | H | P | EXTRA_PASS | InjectFailureAtGui,Fast |
| Test-ButtonPaint.ps1 | N | M | U | — | SourcePath,PreviewPath |
| Test-NpxRecovery.ps1 | Y | Q | — | — | — |
| Test-P2BoundaryGuards.ps1 | N | H | P | — | — |
| Test-P2VisibleWindow.ps1 | N | H | P | — | — |
| Test-ProcessOwnershipCharacterization.ps1 | Y | Q | P | — | — |
| Test-Rc1OsFixtureProvenance.ps1 | Y | Q | — | RC1_G7_PROOF_PASS | — |
| Test-RemoteCharacterization.ps1 | Y | Q | — | — | SourcePath,TracePath |
| Test-RemoteClassifierParity.ps1 | N | H | — | — | BaselineSourcePath |
| Test-RemoteLineClassifier.ps1 | Y | Q | — | — | — |
| Test-Transactions.ps1 | N | O | PN | — | ProjectRoot,SetupPath |
| Test-UiLifecycle.ps1 | Y | Q | — | — | ProjectRoot |
| Test-UpdateNoticeClick.ps1 | Y | Q | P | — | ProjectRoot |
| Test-UpdateNoticeVersionRefresh.ps1 | Y | Q | — | — | ProjectRoot |
| Test-V160BannerDpi.cs | N | S | U | RDC_V160_BANNER_PASS | — |
| Test-V160HeaderViewport.ps1 | N | Q | — | RDC_HEADER_VIEWPORT_PASS | — |
| Test-V160LatestContract.ps1 | N | F | — | RDC_LATEST_CONTRACT_PASS | — |
| Test-V160LegacyRetirement.cs | N | S | — | — | — |
| Test-V160MonitorGeometry.cs | N | M | U | RDC_V160_MONITOR_PASS | — |
| Test-V160OwnedChildPath.ps1 | N | O | P | RDC_P7_CHILD_PATH_PASS | — |
| Test-V160PortablePrerequisites.cs | N | S | — | RDC_V160_PORTABLE_PREREQ_PASS | — |
| Test-V160QuotaRefreshPolicy.cs | N | S | — | RDC_V160_QUOTA_POLICY_PASS | — |
| Test-V160ScrollbarCapsule.ps1 | N | Q | — | RDC_SCROLLBAR_CAPSULE_PASS | — |
| Test-V160StartupGlyphs.ps1 | N | Q | — | RDC_STARTUP_GLYPHS_PASS | — |
| Test-V160Wordmark.ps1 | N | Q | — | RDC_WORDMARK_PASS | — |
| Test-V161FailedSessionReport.cs | N | S | — | RDC_V161_FAILED_REPORT_PASS | — |
| Test-V161PrerequisiteDiagnostics.cs | N | S | — | RDC_V161_PREREQUISITE_CS_PASS | — |
| Test-V161PrerequisiteDiagnostics.ps1 | N | Q | — | RDC_V161_PREREQUISITE_DIAGNOSTICS_PASS | — |
| Test-V16AccountButtonCentering.ps1 | Y | Q | U | RC1_ACCOUNT_BUTTON_GROUP_CENTER_PASS | — |
| Test-V16ActivityPaneMinimum.ps1 | Y | Q | — | RC1_ACTIVITY_MINIMUM_PASS | — |
| Test-V16AppIconV04.ps1 | Y | Q | — | RC1_APP_ICON_V04_PASS | SetupPath,LauncherPath |
| Test-V16AutoConnectPreference.ps1 | Y | Q | — | RDC_AUTOCONNECT_PASS | — |
| Test-V16BannerUptimeContract.ps1 | Y | Q | — | RC1_BANNER_UPTIME_PASS | — |
| Test-V16BuildIsolation.ps1 | Y | Q | P | RC1_BUILD_ISOLATION_PASS,RC1_F1_NEGATIVE_PASS | InjectFailure |
| Test-V16DividerPalette.ps1 | N | V | G | RDC_DIVIDER_PALETTE_PASS | — |
| Test-V16FullHostUpdate.ps1 | N | A | P | RDC_FULL_HOST_UPDATE_PASS | Package |
| Test-V16FullOriginalStartupHeader.ps1 | Y | V | — | FULL_ORIGINAL_HEADER_PASS | — |
| Test-V16GpuModalOcclusion.ps1 | Y | M | U | RC1_GPU_MODAL_LAYERING_PASS | — |
| Test-V16GpuSoftwareFallback.ps1 | Y | Q | — | RDC_SOFTWARE_DIVIDER_PASS | — |
| Test-V16HeaderDepth.ps1 | N | M | U | RDC_HEADER_DEPTH_PASS | SourcePath,OutputRoot,Preview |
| Test-V16HostCapturedSessions.ps1 | N | O | — | RDC_HOST_LOG_PASS | — |
| Test-V16IdleHostHandoff.ps1 | Y | O | — | RC1_IDLE_HANDOFF_PASS | — |
| Test-V16LegacyAutoMigration.ps1 | N | H | P | RDC_LEGACY_AUTO_MIGRATION_PASS | Stage |
| Test-V16LegacyBridgeDelivery.ps1 | N | H | NG | RDC_LEGACY_DELIVERY_PASS | Stage |
| Test-V16LegacyMigrationLease.ps1 | N | H | P | RDC_V16_LEGACY_LEASE_PASS | — |
| Test-V16LegacyReleaseBuilderGate.ps1 | Y | Q | — | — | — |
| Test-V16LowerActivityRail.ps1 | Y | Q | U | RC1_LOWER_ACTIVITY_RAIL_PASS | — |
| Test-V16ManagedGuiStartupContract.ps1 | Y | Q | — | RC1_MANAGED_STARTUP_CONTRACT_PASS | — |
| Test-V16ManagedGuiTicketOs.ps1 | N | O | — | OS_MANAGED_GUI_TICKET_PASS | TimeoutSeconds |
| Test-V16ManualSetupPrompt.ps1 | Y | Q | R | RC1_MANUAL_SETUP_PROMPT_PASS | — |
| Test-V16ManualSetupUpgrade.ps1 | N | O | — | RC1_MANUAL_SETUP_PASS | — |
| Test-V16MenuInteraction.ps1 | N | M | U | RDC_MENU_INTERACTION_PASS | SourceRoot,OutputRoot |
| Test-V16MetadataTransaction.ps1 | N | O | R | RDC_V16_METADATA_PASS | — |
| Test-V16ModalDepth.ps1 | N | M | U | MODAL_DEPTH_PASS | SourceRoot |
| Test-V16NodePrerequisite.ps1 | Y | Q | P | RDC_NODE_PREREQUISITE_PASS | — |
| Test-V16ObservedRemote.ps1 | Y | Q | P | RC1_OBSERVED_REMOTE_PASS | InspectLive |
| Test-V16OwnedCapturedLog.ps1 | N | O | — | RC1_CAPTURE_PASS | — |
| Test-V16OwnedJobStop.ps1 | N | O | P | RC1_OWNED_JOB_PASS | — |
| Test-V16OwnerAccountFooterLanguage.ps1 | Y | Q | — | RC1_OWNER_ACCOUNT_FOOTER_PASS | — |
| Test-V16OwnerAccountSwitch.ps1 | Y | O | P | RC1_OWNER_SWITCH_PASS | — |
| Test-V16OwnerAccountSwitchDialog.ps1 | Y | Q | P | RC1_OWNER_ACCOUNT_SWITCH_DIALOG_PASS | — |
| Test-V16OwnerAdaptiveJournal.ps1 | Y | Q | — | RC1_ADAPTIVE_JOURNAL_PASS | — |
| Test-V16OwnerAddType.ps1 | Y | Q | — | — | — |
| Test-V16OwnerBannerInset.ps1 | Y | V | U | RC1_OWNER_BANNER_INSET_PASS | — |
| Test-V16OwnerBoundaryStatic.ps1 | Y | F | — | RC1_OWNER_BOUNDARY_PASS | — |
| Test-V16OwnerCompactJournal.ps1 | Y | Q | — | RC1_COMPACT_JOURNAL_PASS | — |
| Test-V16OwnerContract.ps1 | Y | Q | — | V16_OWNER_CONTRACT_PASS | InjectFailure |
| Test-V16OwnerDialogLanguage.ps1 | N | Q | — | RC1_OWNER_DIALOG_LANGUAGE_PASS | — |
| Test-V16OwnerEmojiFont.ps1 | Y | Q | — | RC1_OWNER_EMOJI_FONT_PASS | — |
| Test-V16OwnerEmojiPalette.ps1 | Y | V | — | RC1_OWNER_EMOJI_PALETTE_PASS | — |
| Test-V16OwnerFallbackLanguage.ps1 | N | Q | — | RC1_FALLBACK_LANGUAGE_PASS | — |
| Test-V16OwnerGuiRemoteRevision.ps1 | Y | C | — | RC1_OWNER_GUI_REVISION_PASS | — |
| Test-V16OwnerHeaderStatusRu.ps1 | Y | Q | — | RC1_OWNER_HEADER_STATUS_PASS | — |
| Test-V16OwnerHelpFooterLayout.ps1 | Y | Q | U | RC1_HELP_FOOTER_GEOMETRY_PASS | — |
| Test-V16OwnerHelpJournalRoute.ps1 | Y | Q | U | RC1_HELP_JOURNAL_ROUTE_PASS | — |
| Test-V16OwnerIdentityHeader.ps1 | Y | Q | — | RC1_OWNER_IDENTITY_PASS | — |
| Test-V16OwnerJournalBottomGap.ps1 | Y | Q | — | RC1_OWNER_BOTTOM_GAP_PASS | — |
| Test-V16OwnerJournalLanguage.ps1 | N | Q | — | RC1_OWNER_JOURNAL_LANGUAGE_PASS | — |
| Test-V16OwnerLanguage.ps1 | N | Q | — | RC1_OWNER_LANGUAGE_PASS | — |
| Test-V16OwnerLiveActivity.ps1 | Y | F | — | RC1_LIVE_ACTIVITY_PASS | — |
| Test-V16OwnerMenuVisual.ps1 | Y | Q | — | RC1_OWNER_MENU_VISUAL_PASS | — |
| Test-V16OwnerModalVisualStyle.ps1 | Y | Q | U | RC1_MODAL_BUTTON_VISUAL_PASS | — |
| Test-V16OwnerQuotaFooter.ps1 | Y | Q | — | RC1_QUOTA_FOOTER_PASS | — |
| Test-V16OwnerRawLog.ps1 | Y | Q | — | RDC_OWNER_RAW_LOG_PASS | — |
| Test-V16OwnerRealUpdateNotice.ps1 | Y | Q | — | RC1_OWNER_REAL_UPDATE_NOTICE_PASS | — |
| Test-V16OwnerRemainingLanguage.ps1 | N | Q | — | RC1_REMAINING_LANGUAGE_PASS | — |
| Test-V16OwnerRemoteState.ps1 | Y | F | — | RC1_OWNER_REMOTE_STATE_PASS | — |
| Test-V16OwnerSandboxVisual.ps1 | N | M | U | — | OutputDir |
| Test-V16OwnerStagePackage.ps1 | Y | Q | — | RC1_OWNER_STAGE_PASS | InjectFailure |
| Test-V16OwnerStatusCapsule.ps1 | Y | V | UG | RC1_STATUS_CAPSULE_PASS | — |
| Test-V16OwnerStopHelpDialogs.ps1 | Y | Q | — | RC1_OWNER_STOP_HELP_DIALOGS_PASS | — |
| Test-V16OwnerToolJournal.ps1 | Y | F | — | RC1_OWNER_TOOL_JOURNAL_PASS | — |
| Test-V16OwnerTrayMenu.ps1 | Y | Q | UP | RC1_OWNER_TRAY_MENU_PASS | — |
| Test-V16OwnerTreeStop.ps1 | Y | Q | — | RC1_G7_TREE_PASS | — |
| Test-V16OwnerUpdateDemo.ps1 | Y | V | — | RC1_OWNER_UPDATE_DEMO_PASS | — |
| Test-V16OwnerUpdateNoticeLanguage.ps1 | N | Q | — | RC1_OWNER_UPDATE_NOTICE_LANGUAGE_PASS | — |
| Test-V16OwnerUpdateWidth.ps1 | Y | Q | U | RC1_OWNER_UPDATE_WIDTH_PASS | — |
| Test-V16OwnerVersionTextUp1Pixel.ps1 | Y | V | U | RC1_VERSION_TEXT_UP1_PIXEL_PASS | — |
| Test-V16OwnerWindowMinimumContract.ps1 | Y | Q | — | RC1_OWNER_WINDOW_MINIMUM_PASS | — |
| Test-V16PackageManifestNegative.ps1 | Y | Q | — | RC1_F1_NEGATIVE_PASS | — |
| Test-V16PortableDoubleClick.ps1 | N | A | — | RC1_PORTABLE_DOUBLE_CLICK_PASS | PortableZip,UseSystemDesktop |
| Test-V16PortableLauncherContract.ps1 | Y | Q | — | RC1_PORTABLE_LAUNCH_CONTRACT_PASS | — |
| Test-V16PortableOneDrivePath.ps1 | Y | O | — | RC1_PORTABLE_ONEDRIVE_PATH_PASS | — |
| Test-V16ProductHostGuiSource.ps1 | Y | Q | UP | RC1_PRODUCT_SOURCE_PASS | — |
| Test-V16PublicStartup.ps1 | N | A | R | RDC_PUBLIC_STARTUP_PASS | Package,PriorPackage |
| Test-V16QualificationPackage.ps1 | N | A | — | RDC_V16_QUALIFICATION_PASS | Package,ExpectedVersion,PublicPreflight |
| Test-V16QuotaDisplayToggle.ps1 | Y | Q | P | RC1_QUOTA_DISPLAY_TOGGLE_PASS | — |
| Test-V16QuotaMenuCheckbox.ps1 | Y | Q | — | RC1_QUOTA_MENU_CHECKBOX_PASS | — |
| Test-V16QuotaOAuthPoll.ps1 | Y | Q | P | RC1_QUOTA_OAUTH_PASS | — |
| Test-V16R2ReadinessProof.ps1 | Y | O | P | RC1_R2_READINESS_PROOF_PASS | PackagedRuntimeDll |
| Test-V16R3ObserverBufferedLines.ps1 | Y | C | — | RC1_R3_BUFFERED_LINES_PASS | PackagedObserverPath |
| Test-V16R3ObserverStreamAfterFailure.ps1 | Y | C | — | RC1_R3_PARTIAL_STREAM_PASS | PackagedObserverPath |
| Test-V16RawLogParts.ps1 | Y | C | — | RDC_RAW_LOG_PARTS_PASS | — |
| Test-V16RawLogPumpFailures.ps1 | Y | C | — | RDC_LOG_PUMP_PASS | — |
| Test-V16RawLogSessions.ps1 | Y | C | — | RDC_LOG_SESSIONS_PASS | — |
| Test-V16Rc1DiagnosticCapture.ps1 | Y | Q | P | DIAG_DRYRUN_PASS,DIAG_SELFTEST_PASS,RC1_DIAGNOSTIC_TEST_PASS | — |
| Test-V16ReadyLossFailClosed.ps1 | Y | C | — | RC1_READY_LOSS_FAIL_CLOSED_PASS | — |
| Test-V16ReleaseDurableStage.ps1 | Y | Q | — | — | — |
| Test-V16ReleaseInstallPolicy.ps1 | Y | Q | — | RC1_RELEASE_INSTALL_POLICY_PASS | — |
| Test-V16ReleaseInstallerLanguage.ps1 | N | Q | — | RC1_RELEASE_INSTALLER_LANGUAGE_PASS | — |
| Test-V16ReleaseInstallerSandboxVisual.ps1 | N | M | U | — | OutputDir |
| Test-V16ReleaseMaintenance.ps1 | Y | Q | — | RC1_RELEASE_MAINTENANCE_PASS | — |
| Test-V16ReleasePathDialog.ps1 | Y | Q | — | RC1_RELEASE_PATH_DIALOG_PASS | — |
| Test-V16ReleaseReviewArtifact.ps1 | N | A | P | RDC_RELEASE_REVIEW_PACKAGE_PASS,RDC_V16_REVIEW_ARTIFACT_PASS | Archive,Checker |
| Test-V16ReleaseReviewPackage.ps1 | Y | Q | P | RDC_RELEASE_REVIEW_PACKAGE_PASS,RDC_V16_RELEASE_REVIEW_PASS | — |
| Test-V16ReleaseSetupSandbox.ps1 | Y | O | — | — | — |
| Test-V16ReviewR2006.ps1 | N | A | N | RDC_R2_006_PASS | Package,LiveGitHub |
| Test-V16ReviewR2Fixes.ps1 | N | A | PN | RDC_REVIEW_FIX_PASS | Package |
| Test-V16ShortcutStaging.cs | N | S | — | RDC_SHORTCUT_STAGING_PASS | — |
| Test-V16StandaloneSetup.ps1 | N | A | — | RC1_STANDALONE_EXE_PASS | SetupPath |
| Test-V16ThirdPartyNotices.ps1 | Y | Q | — | RC1_THIRD_PARTY_NOTICES_PASS | — |
| Test-V16TicketRecovery.ps1 | Y | Q | — | RC1_TICKET_TEST_PASS | — |
| Test-V16TrayGuiActivation.ps1 | Y | O | — | RC1_GUI_ACTIVATION_CONTRACT_PASS | — |
| Test-V16TrayV04Visual.ps1 | Y | Q | — | RC1_TRAY_V04_FINAL_VISUAL_PASS | — |
| Test-V16UpgradeRollback.ps1 | Y | Q | — | RC1_U1_DISPOSABLE_PASS | — |
| Test-V16Utf8StreamIntegrity.ps1 | Y | C | — | RC1_UTF8_STREAM_PASS | — |
| Test-V16WindowsAutostart.ps1 | Y | O | R | RDC_STARTUP_PASS | — |
| Test-WindowLifecycleCharacterization.ps1 | Y | Q | P | — | — |

## Initial decisions / unresolved coverage

- R09 first retains current functional/security contracts; no deletion based on counts. C tranche prioritizes fail-closed readiness, observer partial/buffered lines, UTF-8 integrity, raw log rotation/pump/session recovery, GUI snapshot revision. Confirm source and bounded local fixtures before adding to a qualified profile.
- H historical tests are not automatically obsolete: retain retirement guards and transfer any unique negative case to current behavior before archive. In particular legacy auto-migration/delivery/lease differ from the still-relevant negative retirement gate.
- V candidates: exact palette and historical pixel offset assertions are change-specific; retain contrast if required, semantic state mapping, asset identity and layout safety; replace exact baseline source equality with behavior checks where feasible. No aesthetic changes or test deletion approved by this register.
- A/O/M routes require exact package, isolated test root, appropriate OS/desktop and/or explicit authority; no live Remote, security policy modification, reboot or unrelated process stop. A text scan is not runtime coverage.
- Next: inspect dependencies and assertions per suite, map to risks in NEXT-R09-TEST-STRATEGY.md, run reviewed tranches with reports; then build consolidated Full and Release profiles. Maintain separate NOT CHECKED for unsupported gates.

## First reviewed core tranche — actual run (2026-11-28)

Reviewed source headers, assertion/marker contracts and fixture side effects for the C route; observer functions are dot-sourced as definitions, identity checks are replaced with synthetic fixtures before polling. Raw-log tests use GUID-scoped Temp roots and synthetic data; no normal Host construction or real Remote/network. No process-tree trial was included in this tranche.

Actual STARMER run 59283794d6dc4eb49693c9ed23c9e43e: 8/8 suites, 169/169 reported assertions, exit 0, 6.83 s, zero syntax errors in the derived audit harness. Exact baseline d9b3539, dirty=true (new QA-only scripts); harness derived from the current runner with only the fixed C suite list and AuditCore report label, SHA256 DEEB0F41A98AA4B51010BF32161F63E4473278556B25BF21D1A11DE080445F5F. Retained locally in isolated worktree Scripts/Invoke-RdcAuditCore-20261128.ps1 and reports in Temp/RdcRelayTestRunner/run ID. AuditCore is not an added product/profile interface. Full and Release remain NOT CHECKED; no clean-commit or independent qualification claim.

| Suite | Assertions | Contract |
| --- | ---: | --- |
| Test-V16ReadyLossFailClosed.ps1 | 52 | Genuine positive evidence, stale/negative proof, reject historical evidence |
| Test-V16R3ObserverBufferedLines.ps1 | 23 | Buffered complete lines survive callback failure |
| Test-V16R3ObserverStreamAfterFailure.ps1 | 19 | Partial-stream recovery and locked-file failures |
| Test-V16Utf8StreamIntegrity.ps1 | 24 | Split multibyte input, rotation and correct decoding |
| Test-V16RawLogParts.ps1 | 15 | Bounded byte sink, parts and collision refusal |
| Test-V16RawLogPumpFailures.ps1 | 11 | Overflow, storage/read faults and cleanup |
| Test-V16RawLogSessions.ps1 | 13 | Session publication, retained previous data, interrupted cleanup |
| Test-V16OwnerGuiRemoteRevision.ps1 | 12 | Snapshot revision progresses independently of Host event; GUI refresh contract |

Keep these behavior/negative cases. GUI revision and readiness also contain source-text assertions: replace fragile implementation assertions only when equivalent behavior-level seam exists, not just because a refactor changes source.

## Confirmed examples of change-specific assertions

- Test-V16DividerPalette.ps1: baseline Git blobs at 351109b/e232b1e, exact shader substitutions, exact RGB constants and byte-equivalent source spans; 34 previous assertions are a change qualification, not 34 independent behaviors. Includes syntax and base contrast checks; preserve necessary non-aesthetic checks separately. Test-V16GpuSoftwareFallback.ps1 already checks state mapping, recovery, hardware tier fallback, partial initialization and drag behavior; it also contains exact RGB and paint geometry. Consolidate duplicated color assertions; retain semantic mapping and essential fallback/paint safety. Do not change product palette.
- Test-V16OwnerVersionTextUp1Pixel.ps1: exact historical 1px version-label shift, pixel-by-pixel equivalence outside target and legacy frame; archive candidate after confirming readable/unclipped version text and actionable update geometry are otherwise protected.
- Test-V16OwnerStatusCapsule.ps1: compares historic 05bf30c source and exact geometry/pixels including old legacy circle; isolate actual status representation and nonclipping before retiring historical comparisons. Prior reported extracted C# compile issue remains a harness investigation, not proof of runtime regression.
- Legacy migration tests cover retired delivery/migration routes; keep current retirement guard Test-V16LegacyReleaseBuilderGate.ps1 until exact current absence/negative update behavior has replacement coverage.

No pruning yet. Need review the remaining 128 baseline files outside the 5 previously reviewed Fast and 8 C suites at assertion/dependency level as appropriate; routing is complete, deep audit is not. In particular verify OS fixture ownership and artifact paths, resolve inconsistent outcome markers, establish coverage of updater/installer failure and rollback, UI accessibility/keyboard and real mixed-DPI, and measured long-run resource behavior. The latter are candidate gaps, not proven missing coverage until the rest of the suite is inspected.

## Deep audit update (2026-11-29)

See [NEXT-R09-TEST-AUDIT-SECURITY-RELEASE.md](NEXT-R09-TEST-AUDIT-SECURITY-RELEASE.md) for per-suite decisions, two reproduced stale assertions and current-vs-historical release build dependency evidence. Initial route H for Test-V16LegacyMigrationLease.ps1 is superseded: current release builder still compiles and uses the lease, so retain and move to isolated OS review. Initial routing counts above remain historical inventory, not an updated qualification manifest. Current audit runs: 10 passing numbered suites / 171 assertions, two failing suites, plus standalone retirement guard PASS. No tests deleted, no actual package built or release qualified.

## UI/OS deep audit update (2026-11-29)

See [NEXT-R09-TEST-AUDIT-UI-OS.md](NEXT-R09-TEST-AUDIT-UI-OS.md). Two isolated hidden-control/source runs: 21/21 suites, 694 reported assertions, 15.33s summed time; no real GPU/interactive/OS qualification. Keep behavioral state, locale, privacy, scrolling, measured pane bounds, and fallback contracts; consolidate duplicated resource, sizing and paint cases. Several Q-route UI scripts call Form.Show/ShowDialog and require separate isolated desktop review. Ten current OS fixture routes reviewed at source triage level; no actual process/registry trial in this tranche. No pruning, product changes or Full/Release qualification.

## First cleanup update (2026-11-29)

See [NEXT-R09-TEST-AUDIT-CLEANUP.md](NEXT-R09-TEST-AUDIT-CLEANUP.md), commit 7ff88fe. Remaining top-level source routes and key helper dependencies reviewed, full unique-case/nested fixture audit still pending. R09 branch head 6d57611 includes three corrected/simplified tests, new behavior-based update geometry and removal of one historical one-pixel script (legacy runner reference replaced). Baseline inventory above unchanged as historical record. Actual AuditCleanup 5/5 suites 92/92 PASS, 3.15s; two synthetic geometry defects caught; original source unchanged. Full/Release remain NOT CHECKED.
