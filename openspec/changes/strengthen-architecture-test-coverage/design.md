# Design

## Context

The schema reset changes which compatibility tests apply. A repeatable baseline will expose regressions during later moves. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Characterize behavior at public entry points. Keep performance observations separate from correctness assertions.

## Decisions

Extend SessionCommandTests and OpenWorkoutTests only for gaps. Use two store instances on one directory and a controlled clock to reproduce retries and timer boundaries. A memory-only double would miss coordination failures.

## Risks / Trade-offs

Concurrent scheduling can hide conflicts. Assert persisted outcomes after a fresh open and distinguish simulated writers from real locked controls.

## Migration Plan

Run before moving APIs. Record toolchain, seed size, build mode, device and timings so the benchmark phase can repeat the workload.
