# Design

## Context

TrainingTabView, WorkoutSessionView and SessionControlIntent coordinate overlapping session actions. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Preserve SessionCommand identity, snapshots and WorkoutTimeline semantics. Exclude platform delivery from the write lock.

## Decisions

Share start, load, log, timer, rest, adjustments, finish and discard operations. Keep read, validation, timer reconciliation, mutations, receipt and save inside one coordinated write. Extract pure decisions into TrainingDomain only when they need no context. Publish effects after success.

## Risks / Trade-offs

An already-applied operation or failed refresh can cause duplicate writes. Preserve command IDs for retries, distinguish stale controls and reload committed state without replaying effects.

## Migration Plan

Move one action family at a time across both UI and SessionControlIntent. Preserve locked preparation refresh and map errors at the entry point. Revert individual callers with their matching tests.
