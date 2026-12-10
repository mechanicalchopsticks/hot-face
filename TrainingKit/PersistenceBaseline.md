# Training persistence baseline

Use these checks before moving session operations across modules. Each access to the session fixture's store creates a new repository over the same temporary directory. The repository coordinates every operation and opens a fresh context.

See the [step 12 comparison and storage decision](PersistenceBenchmark.md) for the matched Release runs after the refactor.

## Coverage map

| Risk | Tests in TrainingRepositoryTests | Evidence after reopening |
| --- | --- | --- |
| Session recovery | OpenWorkoutTests.reopeningAfterRestLeavesTheNextSetWaiting, SessionCommandTests.timedWorkoutRecoversPauseAndLogsOnlyPerformedSeconds | The pending exercise and set survive rest expiry. Pause, recorded duration and the final summary survive recovery. |
| Replay | SessionCommandTests.replaysAStoredReceiptAfterSessionClosure, recoversEveryTransitionAndIgnoresRepeatedTaps | Reusing a command ID after closure preserves the original set, timestamp and result. Repeated actions do not advance twice. |
| Stale controls | SessionCommandTests.cancelledPreparationUnlocksExercisesAndRejectsOldControlsAfterRestart, lockedControlsRejectStaleSetsRestAndClosedSessions | An old pause cannot alter the restarted timer revision, preparation deadline or pending set. Stale set actions fail during rest and after closure. |
| Timer boundaries | SessionCommandTests.expiryRecordsOneSetAcrossReopens | At 3 s preparation ends. At 8 s a read or rejected stale pause reconciles the five-second hold. Repeated opens preserve the same set ID. At 113 s rest ends and set 2 waits, including an hour after start. |
| Concurrent writes | SessionCommandTests.concurrentWritersPreserveDistinctSetsAndRejectConflicts | Four tasks submit two distinct sets and duplicates. Exactly two writes apply. Conflicting identifiers and performances fail. The closed session contains sets 1 and 2. |

The concurrent test exercises separate store instances in one process. It cannot establish how iOS schedules a locked intent.

## Reproduce the storage measurements

Run from the repository root with no other tests, simulators or builds active. Keep the same toolchain, machine and build configuration when comparing with step 12.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
HOTFACE_MEASURE_STORAGE=1 swift test --package-path TrainingKit -c release --filter measurePersistenceBaseline
```

The opt-in test in [PersistenceBaselineTests.swift](Tests/TrainingRepositoryTests/PersistenceBaselineTests.swift) uses a fixed workout clock and a monotonic measurement clock. Each of 30 trials uses a separate temporary directory. Identifiers are fresh. The data shape, dates, operation order and number of records are fixed.

1. Time the first open-workout lookup in an empty directory, including store creation. This measures a cold store within one process. OS caches remain enabled.
2. Create one gym, one routine, one day and a single four-set exercise with eight repetitions. Start a session. Time ten reads of the pending first set.
3. Time one complete-set command. Then time a pair of tasks writing sets 2 and 3 through separate stores against the same directory. The pair includes task scheduling and both commits. Scheduling can serialize the tasks.
4. Outside the timed intervals, reopen the store, verify set 4 is next, replay all three commands and check that only sets 1, 2 and 3 exist. Discard the temporary directory.

The harness reports nearest-rank percentiles in milliseconds. No timing threshold affects CI. Treat the results as local observations. A small synthetic routine does not predict performance with years of history.

## Reference run on 2026-12-08

Production code at `4b21171`, Apple M2, arm64, macOS 26.6.2 (25G83), Xcode 27.2 (27B52), Apple Swift 6.4.2, SwiftPM Release. One isolated run with no warm-up trials discarded.

| Operation | Samples | Median (ms) | p95 (ms) |
| --- | ---: | ---: | ---: |
| Cold store creation and first query | 30 | 4.259 | 4.426 |
| Open workout read | 300 | 2.018 | 2.365 |
| Single set write | 30 | 5.189 | 5.782 |
| Two writers, elapsed time for both | 30 | 10.353 | 11.111 |

All 30 trials passed the persistence checks. The paired duration alone cannot distinguish lock wait from container creation or other work. Keep the current coordination strategy until the component measurements in step 12.

## Verification evidence

- **macOS, 2026-12-08** — `swift test --package-path TrainingKit` passed 131 functional tests. The one opt-in measurement was skipped in Debug and passed separately in Release. Strict Swift lint passed.
- **iPhone 18 Pro simulator, iOS 27.2, 2026-12-08** — Repeated the step 01 two-process recovery check on a new directory using the same TrainingKit build. The writer created a gym, routine, cycle and two-set workout and logged set 1. The reader verified the same session, gym and routine, one persisted set and set 2 next. This exercised the repository independently of XCTest UI automation.
- **Physical iPhone 15 Pro, 2026-12-08** — Evidence from step 01, PR #15. The user confirmed that one tap on the locked card recorded a single set after reopening. Production code is unchanged in step 02. This hardware check was not repeated and supplies no latency measurements.
