# Design

## Context

TrainingTabView and WorkoutSessionView each manage rendering, reloads and service effects. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep navigation, focus, sheets and rendering in SwiftUI. The persisted workout remains authoritative.

## Decisions

TrainingFeatureModel owns selection, start and recovery. WorkoutSessionModel owns action state, refresh, summary and errors. Inject application operations and effect callbacks. Derive display timing from dates so there is no second timer engine.

## Risks / Trade-offs

A delayed refresh can overwrite a newer session. Check the session identity and revision where available. Reconcile when returning from locked actions.

## Migration Plan

Migrate Train first and active workout second. Retain separate close, finish and discard behavior. Validate each screen before removing its old helpers.
