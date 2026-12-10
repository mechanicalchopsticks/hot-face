# Persistence after the workout refactor

## Workload and reproduction

Measured on 2026-12-09 at production revision `0d1ec8d` (PR #26). The Apple M2, arm64, macOS 26.6.2 (25G83), Xcode 27.2 (27B52), Swift 6.4.2 and SwiftPM Release configuration match the [step 02 reference](PersistenceBaseline.md#reference-run-on-2026-12-08). No simulator, UI test or physical device was used for these timings.

Run from the repository root on an idle Mac with simulators shut down. The runner creates disposable stores and keeps the logs in the temporary directory it prints.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
export PATH="$DEVELOPER_DIR/usr/bin:$PATH"
sh TrainingKit/Benchmarks/measure-persistence.sh
```

The [workload](Tests/TrainingRepositoryTests/PersistenceBaselineTests.swift) uses 30 fresh stores per invocation, the same four-set routine, fixed workout clock and sequence as step 02. Each control or instrumented invocation includes all 30 trials. A preliminary invocation per build warms the host caches and is excluded from the comparison. Three further runs of each variant alternate in the order control, timed, timed, control, control, timed. Each percentile uses nearest rank within one run. The historical reference was one run without a preliminary invocation.

After each trial the test reopens the store, checks that set 4 is next, replays three commands and verifies exactly sets 1–3 and four distinct receipt IDs (start and three completions). No latency threshold gates CI.

## Matched results

All entries are median / p95 in milliseconds. Samples are per run. The three control and instrumented columns are in chronological order within each variant.

| Operation | Samples | Step 02 | Control 1 | Control 2 | Control 3 |
| --- | ---: | ---: | ---: | ---: | ---: |
| First query, new store | 30 | 4.259 / 4.426 | 4.430 / 4.710 | 4.403 / 4.973 | 4.217 / 4.964 |
| Open workout | 300 | 2.018 / 2.365 | 2.046 / 2.474 | 2.035 / 2.388 | 1.990 / 2.376 |
| Single set write | 30 | 5.189 / 5.782 | 5.261 / 6.345 | 5.272 / 5.960 | 5.237 / 5.575 |
| Two writers, pair elapsed | 30 | 10.353 / 11.111 | 10.058 / 11.100 | 10.301 / 11.139 | 9.965 / 10.529 |

| Operation | Samples | Instrumented 1 | Instrumented 2 | Instrumented 3 |
| --- | ---: | ---: | ---: | ---: |
| First query, new store | 30 | 4.176 / 4.603 | 4.307 / 5.161 | 4.210 / 4.966 |
| Open workout | 300 | 1.971 / 2.329 | 2.033 / 2.506 | 1.982 / 2.389 |
| Single set write | 30 | 5.244 / 5.732 | 5.405 / 5.876 | 5.356 / 6.071 |
| Two writers, pair elapsed | 30 | 9.836 / 10.408 | 10.205 / 10.811 | 9.610 / 10.372 |

## Time inside the coordinated store

Only the instrumented Release build defines `HOTFACE_STORAGE_TIMING`. The first interval starts immediately before requesting file coordination and ends inside the accessor. It includes coordinator setup and scheduling as well as contention. The second includes configuration and container construction. The third includes creating a fresh context and running the operation, including any save. The observer records after leaving coordination. Outer elapsed times also include work outside these intervals, such as teardown and task scheduling. Percentiles of different phases cannot be added.

Each cell gives the range of the three run medians / range of the three run p95s in milliseconds. A paired-writer sample is one coordinated write.

| Operation | Samples/run | Coordination | Container | Operation body |
| --- | ---: | ---: | ---: | ---: |
| First query, new store | 30 | 0.494–0.505 / 0.573–0.705 | 3.482–3.575 / 3.855–4.239 | 0.085–0.089 / 0.108–0.138 |
| Open workout | 300 | 0.770–0.799 / 0.866–0.933 | 0.823–0.828 / 1.091–1.168 | 0.262–0.278 / 0.323–0.355 |
| Single set write | 30 | 0.754–0.765 / 0.811–0.878 | 0.800–0.823 / 0.932–0.965 | 2.167–2.279 / 2.409–2.553 |
| One writer in the pair | 60 | 0.866–0.992 / 5.852–5.998 | 1.088–1.108 / 1.180–1.208 | 1.837–1.956 / 2.066–2.211 |

## Separate macOS processes

The original paired writes use two tasks in one process. To isolate the cost of sharing the lock across processes, the runner also measures repeated reads of an initialized empty store. Each instrumented reader warms its own store access once and performs 300 queries. In the paired case both processes signal readiness before the loop. All runs reopen the store and verify zero sets and zero receipts. Each repetition uses fresh directories and independent SwiftPM scratch paths for the two processes.

Ranges use the same median / p95 convention. Each row represents three runs of 300 samples per process.

| Reader | Total (ms) | Coordination (ms) | Container (ms) | Operation body (ms) |
| --- | ---: | ---: | ---: | ---: |
| SOLO | 1.717–1.737 / 1.909–2.010 | 0.748–0.766 / 0.843–0.855 | 0.768–0.786 / 0.894–0.983 | 0.074–0.076 / 0.097–0.102 |
| A | 2.798–2.945 / 3.187–3.379 | 1.830–1.952 / 2.121–2.264 | 0.780–0.808 / 0.916–0.990 | 0.074–0.077 / 0.096–0.101 |
| B | 2.792–2.955 / 3.188–3.419 | 1.831–1.953 / 2.128–2.255 | 0.780–0.803 / 0.949–0.998 | 0.074–0.076 / 0.097–0.102 |

## Decision

**Keep a fresh container and context inside each coordinated operation.** An open workout had a control median of 1.99–2.05 ms against the 2.02 ms reference. Writing one set took 5.24–5.27 ms against 5.19 ms. The control p95 for a write varied from 5.58 to 6.35 ms. Instrumented totals stayed close to the controls, with no consistent shift across all four operations. All 180 measured workout trials passed the set and receipt checks.

Container construction dominated first access to a new store (about 3.5 ms median). On repeated workout reads it cost about 0.83 ms. Waiting to enter coordination dominated the paired writers' tail (5.85–6.00 ms p95). In the process experiment, median coordination time rose from about 0.75 ms alone to 1.83–1.95 ms with two readers. Reads of an empty macOS store cannot predict locked iPhone intent latency or behavior with a long workout history.

These results do not warrant a container-reuse experiment now. The normal build excludes the measurement fields, clock reads and observer. Its coordinated open, read and save path is unchanged. If a device trace later shows user-visible delays, repeat that workload before proposing a different container lifetime. Any such experiment would need to preserve cross-process visibility, replay and reopen recovery, with the existing fresh-container path available for rollback.
