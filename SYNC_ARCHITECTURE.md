# FyneTrack — Sync architecture handoff

## Status

Architecture foundation only. No CloudKit container, entitlement, network sync, UI toggle, or automatic background synchronization is enabled in this build. Existing local JSON/UserDefaults persistence remains unchanged and is the runtime source of truth.

## Target architecture

- Local store: owns planned and actual expenses; app remains usable offline.
- Change journal: records create/update/delete operations as `SyncChange` values. Deletes must be tombstones, not immediate disappearance from the sync history.
- Provider: `ExpenseSyncProvider` abstracts transport. The first implementation should be CloudKit private database; a macOS target can use the same protocol and record schema.
- Coordinator (future): on launch/foreground, reachability recovery, and user-requested sync: fetch remote changes, merge, push pending local changes, persist cursor only after successful application.
- UI: future status such as Not configured / Syncing / Up to date / Needs attention. Never block local editing on sync.

## Record contract

CloudKit record type: `ExpenseChange`.

| Field | Type | Meaning |
|---|---|---|
| recordName | String | `plannedExpense.<lowercase UUID>` or `actualExpense.<lowercase UUID>` |
| entityKind | String | `plannedExpense` / `actualExpense` |
| entityID | String | Stable Expense UUID |
| revision | Int64 | Monotonic revision for that entity |
| modifiedAt | Date | UTC modification timestamp |
| originDeviceID | String | Random installation identifier; not a user identifier |
| isDeleted | Bool | Tombstone marker |
| payload | Data | Codable Expense encoded with ISO-8601 dates; absent for tombstones |

Use the user's **private database**. Do not put financial records in the public database. Store CloudKit change tokens/cursors locally per account/container. CloudKit system fields should be retained by the provider for efficient updates.

## Merge and deletion rules

- Stable Expense UUID is the cross-device identity; never generate a new UUID while importing a remote record.
- Planned and actual expenses are separate entity kinds even if IDs collide.
- A tombstone must be retained long enough for every device to observe it; do not resurrect a deleted expense from an older payload.
- `SyncConflictPolicy` is a deterministic fallback (revision, then modifiedAt, then originDeviceID). Before production, consider field-level merge or explicit conflict resolution for simultaneous edits; simple last-writer-wins can discard one device's changes.
- Validate payload and entity kind before applying. Invalid remote data must not erase local data.
- Cursor advances only after the corresponding batch has been applied and persisted locally.
- Retry transient network errors with backoff; account-disabled and permission errors should surface a non-destructive status.

## Settings and data scope

Initially sync only planned and actual expenses. Do not sync device-specific preferences, notification authorization, icon/theme settings, Premium debug flags, or bank connection toggles. Categories require a later stable-ID merge design before syncing custom category definitions.

## CloudKit setup required by the buyer/developer

1. Enroll the seller/buyer team in Apple Developer Program.
2. Add iCloud capability and CloudKit to the iOS and future macOS targets.
3. Create/select one iCloud container and use the same container identifier in both targets.
4. Add the container entitlement to each target and configure signing/provisioning.
5. Deploy the CloudKit schema to production after testing in development.
6. Implement `CloudKitExpenseSyncProvider` conforming to `ExpenseSyncProvider`, then a coordinator/change journal and connect it to the local store.
7. Test two devices on the same iCloud account, offline edits, reconnect, deletes, duplicate delivery, simultaneous edits, account sign-out, and fresh install/restore.

## macOS portability

Keep `Expense`, `ExpenseCategory`, `SyncChange`, the payload codec, and provider protocol in a shared source module/target. iOS and macOS should have separate UI/app lifecycle layers but the same CloudKit container, record types, IDs, and merge rules. Avoid UIKit-only APIs in the shared data/sync layer.

## Important limitation

This handoff does not claim that synchronization is operational. The current project has no CloudKit entitlement or provider implementation. The code added here defines a compile-time contract and portable data envelope for the next developer; it deliberately does not pretend to connect to iCloud without the required account configuration.
