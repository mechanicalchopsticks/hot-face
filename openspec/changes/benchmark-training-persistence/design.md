# Design

## Context

CoordinatedModelStore constructs a container inside each coordinated operation. Its contribution to latency is unknown. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Measure the finished architecture with the same workloads as the baseline. Exclude production caching changes.

## Decisions

Separate coordination wait, container setup and actual operation time in a test harness. Compare cold launch, repeated reads, set writes and two writers with fixed data. Report sample count, median and tail latency per environment.

## Risks / Trade-offs

Instrumentation and simulator noise can distort results. Use matched release builds, repeated runs and a control without instrumentation. Verify persisted counts on every run.

## Migration Plan

Keep measurements reproducible outside CI timing gates. Recommend a separate optimization only if a repeatable bottleneck is material and correctness checks pass.
