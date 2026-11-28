# Remote state and indicator review — Programmer 7 (2026-11-28)

Scope: published full-Host 1.6.0 candidate bbe367fa92704b0aa40d503a4dd7cb5c8eb6597b, upstream Desktop Commander Remote v0.3.4, managed Host parser/state/GUI/tray/quotas. User rejects additional internet connectivity probes; no new network requests, system changes, credential access or automatic reconnect policy added. External projects read only, no code copied or run.

## Reproduction and findings

- SR-02 HIGH: one failed online row update emits two lines in upstream remote-channel.ts:1685–1693. Its periodic heartbeat uses the serialized status-write path (:1585–1624), unlike a failed initial join (:810–843). In a previously verified quiet session the two lines caused Fault and destroyed the recovery identity; subsequent valid targeted delivery did not clear the red indicator. Read-only diagnosis demonstrated successful targeted commands after the error. No raw logs/identities retained here.
- Fix: separate fixed status-write marker and localized description; previously verified owned identity -> Reconnecting (warning) and revoked strict Ready, initial unknown session -> Fault; existing stronger Fault is not downgraded. Adjacent identical debug/public error suffixes coalesced using transient in-memory fingerprint only; unrelated/standalone errors retained. Recovery only via fresh valid nonduplicate addressed receipt, same previously verified account/device, live owned Job, healthy parser/capture. No strict Ready, new OAuth consent or session acceptance from receipt. Existing eligible quota only after recovery; no quota refresh on uncertain fault.
- SR-03 MEDIUM: upstream v0.3.4 includes actual timer glyph, lock glyph, check mark and specific nested startup channel error. Classifier now accepts those exact framings, without broad prefix matching or arbitrary tool-output parsing.
- SR-04 MEDIUM: expiring the two-minute strict Ready lease reset actual in-flight/hold activity. Same live owned generation's exact quiet-lease transition now preserves real activity, while explicit negative events, process replacement/exit and capture failure override it.
- Capture/log absence or rotation invalidates recovery identity; missing journal takes precedence over the status-write warning. Raw failure strings remain outside IPC and display.
- Review boundary: initial registration failure and background row-ready/presence messages alone still cannot establish strict Ready; only explicit startup proof can. Presence is separate from dispatchability. Remote's status write success can race transport changes and is not a complete end-to-end proof. No passive wrapper can assert whole-network availability or future tool success. Silence keeps previously established quiet presentation but not strict Ready. Unknown future @latest formats need revalidation. Upstream reconnection remains responsible for network/transport recovery; do not restart a healthy agent on a single transient error.
- Historical observed/legacy mode is not part of the public managed-only build; tests cover existing observer contract, no new legacy behavior.

## Research

- https://github.com/wonderwhy-er/DesktopCommanderMCP/blob/v0.3.4/src/remote-device/remote-channel.ts (status write, readiness, heartbeat, channel watchdog)
- https://github.com/wonderwhy-er/DesktopCommanderMCP/blob/v0.3.4/src/remote-device/device.ts (startup, executor recovery, targeted receipt)
- https://github.com/wonderwhy-er/DesktopCommanderMCP/issues/798 and /issues/839 (reported mismatches)
- https://github.com/PeterShanxin/Remote-Commander-Tray (passive CLI observation, wake grace, independent process lifecycle, backoff for actual crashes, no intervention in ordinary network blips; its grace timeout can restore last-known Online without fresh proof, not adopted as proof)
- https://github.com/M47E1/desktop-commander-control-panel (separate channel and remotely verified states, active probe and private vendor interfaces pinned to 0.2.51; useful conceptual distinction but active probes not adopted)
- https://github.com/huseyinozcanasta/desktop-commander-windows-autoreconnect (watchdog)
- https://learn.microsoft.com/en-us/azure/architecture/best-practices/transient-faults (separate transient warning from terminal fault)
- https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/infobar and https://fluent2.microsoft.design/components/web/react/core/messagebar/usage (severity and textual meaning, not color alone).

## Evidence

Isolated source compilation and tests; no real Remote startup, logout, network fault injection, installation or host restart. R2 replay 77, latest contract 36, fail-closed readiness 52, bilingual journal 37, header 117, activity 36, tray 92, quota OAuth 37, tool journal 25, owner state 28, quota footer 35, quota toggle 36 = 608/608, all 12 suites exit 0. Replayed original timeout pair with expired lease and later targeted receipt; duplicate split across polls; unequal suffix; hard/auth faults; identity change; missing log; long call spanning lease expiry; actual glyphs. Source diff whitespace check passes. This is Programmer self-review, not independent Reviewer sign-off. No compiled installer, packaged tests, live fault injection or visual acceptance for this change. Recommend independent review and isolated sandbox validation before merge/release.
