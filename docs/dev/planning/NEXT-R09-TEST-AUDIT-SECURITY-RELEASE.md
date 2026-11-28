# NEXT-R09 — Deep audit: security, process ownership and release routes

2026-11-29, Programmer 8. Baseline engineering source d9b3539bac262ac6f426f5e5fcc3c086878917ce; isolated STARMER QA worktree. Companion to NEXT-R09-TEST-INVENTORY.md and NEXT-R09-TEST-STRATEGY.md. This is a partial deep audit, not a qualified Full/Release profile, independent review or release GO. No existing tests removed or product code changed.

## Observed execution results

Fixed-list QA-only harnesses derived from the existing R09 runner. All harness syntax checks passed. No actual Remote, GUI application, live login, external network request, installer Main or product registry change was performed. Default Test-V16ObservedRemote mode only (no InspectLive). Test-V16QuotaOAuthPoll uses synthetic tokens and an isolated Temp DPAPI vault. Head reports dirty because new QA scripts are untracked; not a clean release qualification.

- AuditSecurity run 0a2cdf237222430489c9e1b6244ba698, SHA256 9E23C8BD49CC848BE222BB41CAF9596CD2C493583260EBB7C8DCA1891AEB7A22, 4.98s, 7 PASS / 2 FAIL, exit 1. Passed suites reported 129 assertions. Two failed suites reported 15 and 4 positive assertions respectively, but are not counted as passed.
- AuditPrerequisites run d07f88d689424fcc8dd27e7d6cce4b65, SHA256 6CC3434CFB961534F49D97C2F3FE5AD0497B273B00A8A05B929A702B4F35A2D0, 2.76s, 3 PASS / 0 FAIL, 42 assertions, exit 0.
- Separate Test-V16LegacyReleaseBuilderGate.ps1 exit 0, exact PASS retired legacy release builder and bridge absent. No numeric summary; adapt completion contract before runner registration.
- Harnesses retained locally as Scripts/Invoke-RdcAuditSecurity-20261128.ps1 and Scripts/Invoke-RdcAuditPrerequisites-20261128.ps1; logs/JSON in system Temp/RdcRelayTestRunner/<run id>.

## Per-suite decisions

Names below omit Test- prefix and .ps1 unless noted. KEEP means the scenario has durable value, not that every assertion is permanent. HOLD means no automatic scheduling until prerequisites, execution safety and route are verified. ARCHIVE CANDIDATE means preserve Git history and any unique current contract before removal; no deletion yet.

| Suite | Reviewed contract / layer | Outcome / proposed disposition |
| --- | --- | --- |
| V16TicketRecovery | Pure product ticket store with synthetic delegate failure, wrong generation, foreign/tampered ticket and scoped cleanup | 15 PASS; KEEP Full; consider security subset Fast |
| V16OwnerTreeStop | Injected fake tree, refusal of adopted/unknown/unexpected child, timeout, surviving process | 18 PASS; KEEP as characterization; does not prove actual managed Job stop |
| V16OwnerContract | Fake process identity PID/birth/session/path/epoch, bounded journal, explicit approval | 17 PASS; KEEP; overlaps tree stop only at ownership predicate, not whole suite |
| V16ManagedGuiStartupContract | Static authenticated GUI-before-Remote start guard | 5 PASS; KEEP current seam; later replace string tests with actual fake startup transitions |
| V16AutoConnectPreference | GUID temp preferences, default/init, malformed marker refusal, persistent owner choice | 14 PASS; KEEP, include in future notification preference coverage |
| V16OwnerIdentityHeader | Reflection parser accepts valid identity, rejects malformed/private input, managed-only snapshot; localized GUI rendering | 15 PASS / 1 FAIL, exit 1; KEEP behavior, replace stale text assertion, add observable localized render fixture |
| V16ObservedRemote | Default offline parser, privacy suppression, bootstrap ordering, fake absence and grace | 23 PASS; KEEP default only; explicit InspectLive outside automatic runner |
| V16QuotaOAuthPoll | Synthetic client auth/response, DPAPI encrypt/replace/read, malformed quota and static PKCE guards | 37 PASS; KEEP, no real OAuth/credential use |
| V16ThirdPartyNotices | Attribution/terms, notice, builder exclusion policy | 4 PASS / 1 FAIL, exit 1; KEEP legal/package contract, update outdated version/notice assumptions |
| V16NodePrerequisite | Synthetic executable metadata, runtime completeness, pinned approved MSI URL/hash, consent order | 18 PASS; KEEP; version/digest pin is supply-chain control, not aesthetic assertion |
| V161PrerequisiteDiagnostics | Fake file metadata and sanitized bounded missing/denied/unsupported observations | 11 PASS; KEEP; distinct from installer policy |
| V16OwnerRawLog | GUID temp raw log ownership, exact-byte copy, foreign/fake denial, rotation | 13 PASS; KEEP privacy and nonmutation |
| V16LegacyReleaseBuilderGate | Retired legacy builder throws, deleted bridge scripts absent | Direct exit 0; KEEP current negative guard and normalize completion marker |
| Rc1OsFixtureProvenance | File-only historical OS fixture ownership, sentinel/hash/PID reuse, refuses foreign cleanup | HOLD until helper and active fixture call sites mapped; retain ownership safeguards |
| V16Rc1DiagnosticCapture | Developer diagnostic dry run/selftest and no-kill/privacy source assertions | HOLD, separate tooling scope; verify Capture-RdcRc1Launch selftest/dryrun, avoid optional live probe |
| V16QuotaDisplayToggle | Isolated prefs, fake worker/timer, localized clicks; actual quota client child in disabled path | HOLD actual child until offline OS fixture; split pure preference/policy from end-to-end opt-out no-network assertion |
| V16OwnerAddType | Current source compile only, output token COMPILE=PASS not numeric | KEEP compile smoke; adapt completion marker and avoid duplicate compile work where coverage equivalent |
| V16PortableLauncherContract | Compiles private launcher as library, 27-member private manifest, no Main | Historical/private route; transfer intent/path/hash/duplicate/foreign checks to exact current public package if uncovered, then archive candidate |
| V16UpgradeRollback | Private U1 PowerShell rollback script, synthetic prior/new payload and active-process refusal | Historical/private route; audit whether helper remains used, transfer failure-before/after publish and foreign/active refusal; archive candidate after coverage |
| V16PackageManifestNegative | G0 blocked preflight six payload digests + marker, duplicate/missing/extra/tamper and packer failure | Historical G0 route; unique negative cases must be mapped to current public Setup/Portable validators before archive |
| V16BuildIsolation | G0 preflight fixture and old stable source checks, nested adversarial test requires exact 16 | ARCHIVE CANDIDATE after preserving no unsafe build/publication and package exclusion checks; old numeric build-release assertion obsolete |
| V16OwnerStagePackage | Noninstallable source review bundle, exact allowlist and private logs/token absence | Historical review route; preserve current package exclusion and privacy checks; archive candidate if no active review consumer |
| V16ReleaseInstallPolicy | Compiles old Installer/Setup.cs, Launcher.cs and older install state/metadata classes; synthetic old shortcut recovery | ARCHIVE CANDIDATE for retired single-process path, transfer unique install identity/downgrade/rollback negatives to current integrated maintenance |
| V16ReleaseSetupSandbox | Compiles old Setup.cs test binary and invokes legacy install/updater routes in temp | ARCHIVE CANDIDATE, do not run on STARMER; not current Setup qualification |
| Transactions | Old Setup filename/layout, actual legacy updater/installer process, lock/rollback/retry | ARCHIVE CANDIDATE after current real isolated locked-file and rollback tests exist; no execution in this audit |
| V16LegacyAutoMigration | Requires retired legacy-migration.ps1 and old flat bridge stage | ARCHIVE CANDIDATE, not current release gate; retain current no-legacy-feed/downgrade checks |
| V16LegacyBridgeDelivery | Requires historical 1.5.18 Desktop Setup, bridge stage and offline HTTP fixture | ARCHIVE CANDIDATE, not current release gate; do not access Desktop or run old binary |
| V16LegacyMigrationLease | Tests real RdcReleaseLegacyMigrationLease.cs with random-root named mutex | **KEEP / reclassify from historical to current isolated OS**: still compiled by Full Host builder and used during current activation recovery. Verify lease scope before running |
| V160LegacyRetirement.cs | Real synthetic HKCU subtree, current metadata transaction legacy refusal and foreign registry preservation | KEEP current negative boundary; compile exact harness in isolated OS qualification, not obsolete merely due to Legacy name |
| V16ReleaseDurableStage + RdcReleaseDurableStageAssertions.cs | Old review-stage class, interruption points, traversal, collision and corrupt journal | Historical review route, not compiled into current Setup; transfer unique durable staging negative cases where missing before archive |
| V16ReleaseReviewPackage | Old inert review package validator/standalone verifier, 27-member set, launches only verifier | Historical review tooling; HOLD; no current release proof, transfer unique negative paths |
| V16ReleaseMaintenance | Older maintenance policy classes, native forms and read-only actual Desktop/local path validation | HOLD: compare against current integrated maintenance (not compiled as direct current Setup dependencies); keep relevant scenario, not old implementation by default |
| V16ReleaseInstallerLanguage | Older generated installer catalog/classes, fixed 36 translations and native controls | HOLD: compare with actual compiled Setup localization; do not maintain retired exact catalog count unless still used |
| V16ReleasePathDialog | Older path dialog classes, path restrictions, UNC/ADS/root refusal | HOLD: identify current installer path contract and preserve necessary negative cases; not proof of current dialog |
| V16OwnerRealUpdateNotice | Mocked old flat stable manifest and action-disabled RC1 route | ARCHIVE CANDIDATE / replace with current Full Host notice tests; retain no stale offer, valid ref, greater version and failure handling |
| V16QualificationPackage | Exact staged manifest, bytes, embedded resources, compiled validators, feed parsing, tampered kind/version | KEEP Release; mandatory trusted freshly built package and explicit expected version; expand independent path/ZIP confinement and exact manifest allowlist before loading assemblies; require build-source checks instead of silent optional pass for required gate |
| V16FullHostUpdate | Current staged update-notice, bytes/hash/Zone.Identifier, active Remote refusal, mock launch | KEEP Release; exact current package, synthetic paths; no real update execution |
| V16ReviewR2Fixes | Exact compiled current Setup, orphan maintenance pair/foreign collision/fresh intent | KEEP Release; parameterize Setup version/name instead of hard-coded v1.6.0; inspect fixture boundaries before execution |
| V16ReviewR2006 | Exact compiled startup intent retirement/rollback and mocked pinned feed; optional live GitHub | KEEP Release offline path; parameterize version; optional LiveGitHub separate explicit qualification, no added routine probes |
| V16PublicStartup | Current dispatcher recovery, prior/public identity and enabled preference, real synthetic HKCU key | KEEP Release with exact prior/current package and isolated OS, not run on live system |
| V16StandaloneSetup | Read-only single EXE extraction/reflection, no Main | HOLD: current version/member/marker compatibility review; preserve standalone embedded payload and no sidecar proof, merge with qualification where equivalent |

## Two reproduced stale assertions

1. Test-V16OwnerIdentityHeader.ps1 expects literal concatenations ('- Device Name: '), ('- Device ID: '), ('- User: '). Baseline rc1-owner-gui.ps1 lines 818-820 instead uses Get-RdcOwnerUiText with owner.fallback.label.user/deviceName/deviceId and the same validated values. Other 15 checks passed. Replace exact syntax assertion with RU/EN observable projection and invalid/missing identity negative tests. Do not alter GUI solely to satisfy the old source assertion; this evidence does not independently prove live display.
2. Test-V16ThirdPartyNotices.ps1 expects builder NOT to contain THIRD_PARTY_NOTICES.txt. Actual build-rc1-full.ps1 lines 111/114 deliberately copies and includes the file; current qualification test checks byte-exact included notice. Also its positive pinned-0.2.52 assertion succeeds only because notice says previously pinned, while current declared channel is latest. Replace with current attribution and release payload contract, exact no upstream npm bundle and byte-identical notice. Do not remove notice. Actual new package has not been built/tested in this audit.

## Release route evidence and risk gaps

Current Scripts/build-release.ps1 is a retirement throw. Current Full Host numeric builder is Scripts/build-rc1-full.ps1 with version/public identity transformations; it compiles Rc1CandidateSetup.cs, Rc1CandidateLauncher.cs, RdcNodePrerequisite.cs, Rc1ManualUpgrade.cs and current metadata/maintenance/lease classes (not old Setup.cs/Launcher.cs or older review-stage policy). Scripts/v16-release-identity.ps1 inserts calls to RdcV16IntegratedMaintenance and RdcReleaseLegacyMigrationLease; integrated maintenance calls RdcV16MetadataTransaction. A test passing against a historical source cannot substitute for current package/OS evidence.

For Release: bind exact commit, runner hash and artifact hashes; require independently validated relative paths, strict allowlist, no duplicate/traversal/reparse, matching Setup embedded and Portable content, no tests/reports/raw logs; explicit gate for current installer real clean install/repair/update/uninstall/rollback on authorized disposable OS. Add bounded locked-file and interrupted transition cases where current coverage is absent; no forced system reboot/production Remote. Actual qualified package not yet produced from d9b3539. Do not load arbitrary package assemblies or run old Setup. Full/Release remain NOT CHECKED. Remaining UI, process ownership OS fixtures, helper dependencies, complete assertion mapping and independent review pending. No pruning until replacement coverage is verified.
