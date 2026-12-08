# HotFace refactoring plan

Use this file as the entry point across sessions. Each change's tasks.md owns completion status. The table gives the recommended order and exit criteria. Planning completion does not imply implementation.

## Resume work

1. Open the branch containing this plan. Check `git status -sb` and `openspec list --json`. Match the names below, ignoring unrelated changes.
2. Start with the first unfinished prerequisite. For an active change run `openspec status --change <name>` and read its proposal, design, applicable specs and first unchecked task. For an archived change look under `openspec/changes/archive/*-<name>/` and use the merged specs. A missing directory alone does not prove completion.
3. When implementing, mark verified tasks in their own checklists. Record the last verified result, environment, remaining blockers and next task in the handoff below. Update links when archiving. Commit the handoff with the work so another checkout can resume.
4. Before closing a change, run `openspec validate <name> --strict`. Follow AGENTS.md for Swift formatting, package tests and lint. Build affected app and extension targets. Record simulator and physical device coverage separately.

## Handoff

- **2026-12-08** — [Consolidate persistence](changes/consolidate-training-persistence/tasks.md), 6/6 tasks complete on `codex/consolidate-training-persistence`. Captured development-v5.store before the schema change. All 130 package tests passed on macOS with Xcode 27.2, including the unreadable store, frozen V5, empty inventories, receipt replay and concurrent writers. Strict Swift lint passed. App and extension built for simulator and device. On the signed iPhone 15 Pro build, the user confirmed that completing a set from the Lock Screen recorded exactly one set after reopening.
- **Simulator evidence** — On a fresh iPhone 18 Pro simulator (iOS 27.2), one process used the public TrainingKit APIs to create a gym, routine, cycle and workout locally and log the first set. A second process reopened the same store and verified the same session, selected gym and routine, exactly one performed set and set 2 next. The separate XCTest UI runs stalled at runner launch and provided no UI result.
- **2026-12-08** — [Coverage baseline](changes/strengthen-architecture-test-coverage/tasks.md), 4/4 tasks complete on `codex/strengthen-architecture-test-coverage` from merged PR #15 (`4b21171`). See the [coverage map, Release measurements and verification evidence](../TrainingKit/PersistenceBaseline.md). All 131 functional tests, the opt-in benchmark and strict lint passed. Two simulator processes verified recovery again. The physical result above applies to the same production code.
- **2026-12-08** — [TrainingApplication](changes/introduce-training-application/tasks.md), 4/4 tasks complete on `codex/introduce-training-application` from merged PR #16 (`46f8265`). The target builds independently with TrainingDomain alone. All 134 functional tests passed on macOS with Xcode 27.2, including in-memory contracts, frozen session and activity payloads, and a disk reopen after command replay. The opt-in benchmark was skipped. Strict Swift lint passed. HotFace and WorkoutLiveActivity built for the iOS 27.2 simulator. No device or UI run for this step.
- **2026-12-08** — [Dependency composition](changes/introduce-dependency-composition/tasks.md), 4/4 tasks complete on `codex/introduce-dependency-composition` from merged PR #17 (`2c8521e`). All 137 functional tests passed on macOS with Xcode 27.2, including retry after an open failure, isolated test stores, shared production paths and injected workout reads. The opt-in benchmark was skipped. Strict Swift lint passed. HotFace and WorkoutLiveActivity built for the iOS 27.2 simulator. With a fresh `HOTFACE_UI_TEST_STORE_ID`, Train showed Squat set 2 of 2 before and after terminating and relaunching HotFace. A separate process verified the same session ID and exactly one persisted set. No physical device run for this step.
- **2026-12-08** — [Gym profile catalog](changes/gym-profile-catalog/tasks.md), 8/8 implementation tasks on `codex/gym-profile-catalog` from merged PR #18 (`53a3159`). Power House Zaragoza v1 covers selectorized stations 14–16 with 5–130 kg in 5 kg increments. The owner confirmed those stations and loads. All other shared inventories inherit the editable defaults. See [build setup](../GymProfiles/README.md) for new checkouts.
- **Verification** — 144 functional tests passed on macOS with Xcode 27.2 and the generated catalog, including the pre-catalog disk fixture, history, archived routines, stale writes, repeated upgrades and local overrides. The benchmark was skipped. One earlier package run stopped with signal 11 in Core Data while creating tables. The retry and final full run passed. Five Python tests, strict lint and strict OpenSpec validation passed. HotFace and WorkoutLiveActivity built for iOS 27.2 Simulator. The packaged JSON matched the validated artifact. After a cold launch failed to return a PID, GymProfileUITests passed on the warm simulator, covering creation, unlink, cancellation and relinking in Settings. The attachment check uses opaque test bytes. Real import and attachment handling belong to routine-photo-import. No physical device test.
- **Next** — After integrating step 05, start [Workout operations, task 1.1](changes/extract-workout-use-cases/tasks.md). Preserve the performance baseline for step 12.

## Delivery sequence

| Step | OpenSpec checklist | Exit evidence |
| --- | --- | --- |
| 01 | [consolidate-training-persistence](changes/consolidate-training-persistence/tasks.md) | One development schema, clean offline setup, safe failure and recovery |
| 02 | [strengthen-architecture-test-coverage](changes/strengthen-architecture-test-coverage/tasks.md) | Command replay, concurrent writes, recovery and reference timings recorded |
| 03 | [introduce-training-application](changes/introduce-training-application/tasks.md) | Portable operations and projections compile without SwiftData or iOS services |
| 04 | [introduce-dependency-composition](changes/introduce-dependency-composition/tasks.md) | App and intent use injectable factories with the same coordinated store |
| 05 | [gym-profile-catalog](changes/gym-profile-catalog/tasks.md) | Offline linking, unlinking, conflict resolution and version upgrades survive reopening |
| 06 | [extract-workout-use-cases](changes/extract-workout-use-cases/tasks.md) | App and locked controls share atomic session operations |
| 07 | [refactor-workout-presentation](changes/refactor-workout-presentation/tasks.md) | Train and active session models own refresh and action state |
| 08 | [isolate-ios-integrations](changes/isolate-ios-integrations/tasks.md) | Locked controls and optional service failures verified on iPhone |
| 09 | [refactor-routine-management](changes/refactor-routine-management/tasks.md) | Routine drafts, cycles and session snapshots retain their semantics |
| 10 | [refactor-gym-management](changes/refactor-gym-management/tasks.md) | Manual gym workflows reuse catalog identity and persistence rules |
| 11 | [refactor-history-and-progression](changes/refactor-history-and-progression/tasks.md) | Stable export, notes and progression results |
| 12 | [benchmark-training-persistence](changes/benchmark-training-persistence/tasks.md) | Matched comparison against step 02 and a documented decision |
| 13 | [consolidate-architecture](changes/consolidate-architecture/tasks.md) | Dependency checks, isolated diagnostics and verified test discovery |

## Decisions to carry forward

- Personal development permits a clean break from the historical SwiftData V1–V5 chain. Keep the new V1 mutable during this period. Document incompatible changes explicitly. Never reset a store automatically on failure or delete personal data as part of applying this plan.
- Preserve original fixtures. Keep compatibility checks for current encoded payloads, app and extension communication, CSV and backups. Profile versions govern content updates independently of the local schema.
- Before distribution to other users, freeze a supported baseline and require upgrade tests. Reconcile private-distribution-validation, private-backup-restore and routine-photo-import with that baseline before their migration tests. Their requirements remain in effect.
- Keep TrainingDomain independent. TrainingApplication owns workflows and contracts. TrainingRepositories owns SwiftData mapping and atomic writes. Platform adapters own effects. SwiftUI owns presentation. Keep SessionCommand, WorkoutTimeline, snapshots, injected clocks and command receipts.
- Step 05 owns catalog reconciliation. Step 10 migrates remaining manual operations. Step 12 measures performance only. Any change to container lifetime needs its own evidence and recovery checks.
