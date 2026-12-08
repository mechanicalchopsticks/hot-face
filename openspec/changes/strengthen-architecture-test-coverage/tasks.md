# Tasks

## 1. Coverage baseline

- [ ] 1.1 Map existing SessionCommandTests and OpenWorkoutTests to recovery, replay, stale revisions and concurrent writers. Record covered cases and fill any gaps with reopened-store assertions.
- [ ] 1.2 Use a fixed clock across preparation, hold and rest boundaries. Verify relaunch does not duplicate a set or skip the next one.

## 2. Reference measurements

- [ ] 2.1 Capture cold open, repeated workout reads, set writes and contending writers on a fixed seed. Save the harness, run command, build settings and results for comparison.
- [ ] 2.2 Record package and simulator results plus a physical locked-control check. Distinguish hardware evidence from simulated concurrency.
