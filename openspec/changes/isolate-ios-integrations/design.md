# Design

## Context

Live Activity updates, HealthKit, audio and notifications currently share coordination with UI and intent code. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep platform entitlements and app-only lifecycle hooks in their valid targets. Preserve the package macOS build.

## Decisions

Use small effect contracts for activity publication, health session lifecycle, audio and notifications. Put portable implementations in TrainingAdapters where supported. Keep intent declarations, delegates and target-bound glue in HotFace. Drive effects from committed state.

## Risks / Trade-offs

Denied permissions and interrupted intents can leave stale effects. Refresh from storage, cancel obsolete cues and retain the preparation-boundary publication before returning.

## Migration Plan

Replace one controller at a time with tests for cancellation and failure. Use a physical phone for locked and suspended operation. Keep the prior wiring available in version control.
