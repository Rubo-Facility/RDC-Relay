# NEXT-R09 — Risk-based test strategy (initial research / audit draft)

2026-11-28, Programmer 8. Applies to the functional release preceding the architecture refactoring. No production change or release GO. Baseline source d9b3539bac262ac6f426f5e5fcc3c086878917ce. The R09 runner remains development-only.

## External guidance reviewed

- [Microsoft Learn: unit test best practices](https://learn.microsoft.com/en-us/dotnet/core/testing/unit-testing-best-practices) and [Testing in .NET](https://learn.microsoft.com/en-us/dotnet/core/testing/): isolate dependencies, use deterministic inputs, distinguish unit and integration tests, test observable behavior rather than incidental implementation. Characterization tests may temporarily inspect internals when no seam exists; retire those assertions only after equivalent behavior is protected.
- [The Practical Test Pyramid](https://martinfowler.com/articles/practical-test-pyramid.html): prefer inexpensive focused checks, selected contract/integration tests and fewer broad end-to-end scenarios. No numeric ratio or coverage target adopted.
- [Microsoft Win32 UI Automation](https://learn.microsoft.com/en-us/windows/win32/winauto/uiauto-usefortesting) and [accessibility testing](https://learn.microsoft.com/en-us/windows/win32/winauto/testing-tools): exercise controls through scoped stable automation identifiers and control patterns, validate enabled state, focus and keyboard navigation rather than fixed screen coordinates. Inspect/Accessibility Insights are candidates, not installed.
- [High-DPI desktop application development](https://learn.microsoft.com/en-us/windows/win32/hidpi/high-dpi-desktop-application-development-on-windows): physical mixed-DPI monitor transitions, changing scale and docking/undocking are distinct from synthetic layout geometry; verify clipping, hit regions, minimum bounds and redraw, not exact palette values.
- [Pester mocking](https://pester.dev/docs/usage/mocking), [TestDrive](https://pester.dev/docs/v5/usage/testdrive), [test reports](https://pester.dev/docs/usage/test-results): isolated fixtures and structured reports; evaluate Pester for new PowerShell tests, no mandatory dependency or rewrite yet. Future .NET test framework selection belongs with R06; preserve behavior fixtures.
- [Windows Job Objects](https://learn.microsoft.com/en-us/windows/win32/procthread/job-objects): evaluate proven ownership of a runner's test child tree with bounded shutdown, no global process-name kills. Current pilot stops scheduling on unresolved timeout; no claim of full tree containment.
- [Application Verifier](https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/application-verifier): potential isolated native interop/handle stress tool, not a blanket managed-code gate, no host instrumentation or OS policy change.

## Initial inventory (actual read-only STARMER scan)

Tracked top-level Test-*.ps1: 133, Test-*.cs: 8. Legacy Invoke-V16Rc1SafeRegression.ps1 lists 87 distinct scripts; all present, 46 PowerShell test scripts outside its list. Exclusion does not prove missing coverage: some are legacy, manual, package-dependent or invoked indirectly. Keyword triage found 29 process, 4 network, 2 registry matches in test sources; text matches are not proof of runtime side effects or safety. Classify by execution route and dependency before enabling any suite. Test script count is not assertion coverage.

## Coverage matrix to verify, not confirmed coverage

| Risk / behavior | Preferred layer | Essential scenarios |
|---|---|---|
| Parser / state / auth | Fast deterministic fixtures | valid, unknown, malformed, nested tool output, expired proof, event order, identity change, duplicate markers |
| Ownership / IPC | Full isolated integration | wrong session/ticket/generation, stale snapshot, interrupted writes, fake child exit, foreign process refused, intentional stop |
| Sleep / recovery | Full fake clock + OS qualification | suspend/resume, stale proof, active tool, five bounded retry attempts, no auth retry loop, intentional stop; real reboot only authorized isolated test |
| Updates / installer | Release exact artifacts + disposable OS | clean install, repair, update, uninstall, rollback, corruption, interrupted steps, hash/version consistency, no test payload |
| UI / tray | targeted geometry + UIA + visual acceptance | keyboard/focus, actions, disabled state, min-size, DPI transition, GPU/software fallback, no clipping |
| Resources / long runs | isolated bounded stress | repeated GUI/tray cycles, CPU, memory, GDI/USER handles, log rotation and recovery; compare baselines, avoid arbitrary limits |
| Privacy / diagnostics | deterministic negative tests | allowlisted copy output, no secrets, account/device identifiers or raw tool payload; no added network probes |

## Audit rules

For each suite record scenario ID, risk, tested contract, test layer, fixture/OS dependency, side effects, profile, duration, outcome signal, overlap, disposition (keep/merge/rewrite/archive/manual) and evidence. Map requirements and failure modes to coverage; identify gaps separately from stale assertions. Preserve negative/security and artifact gates. Archive exact visual change-baseline checks only after replacement or documented non-necessity. No deletion in this step. No arbitrary percentage of tests to delete. Prefer table-driven cases, controllable clocks, fake Remote log inputs, per-test isolated temporary directories and stable result schema. No live Remote, external service probes, auth interaction, restart, registry/security changes or third-party installation without explicit separate authority. Full and Release remain NOT CHECKED until safely qualified. Release qualification requires exact source/artifacts and manual acceptance; a Fast PASS is not release GO.

## Initial implementation

Runner and self-test are isolated in feature/next-r09-test-runner. A later audit will produce the actual per-suite classification and a risk-based gap matrix; this document defines the method, not the completed audit. No new test framework or tool installed.
