# Design

## Context

Views and intents construct stores and reach shared controllers directly. This makes failure paths difficult to reproduce. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Allow separate app and intent lifetimes. Keep simulator test-store selection and shared production paths.

## Decisions

Build factories at HotFace startup and intent entry points. Inject a clock and narrow operations through initializers. Resolve platform singletons only in live wiring as each flow migrates. A global service locator would hide dependencies in tests.

## Risks / Trade-offs

An eagerly opened store can break recovery or hold a stale context. Use a throwing factory and preserve the existing per-operation coordination.

## Migration Plan

Wire a single open-workout read first. Compare live and fake outcomes, then expose the same composition pattern to catalog Settings. Leave other callers for their feature changes.

## Settings handoff

In `gym-profile-catalog`, build the profile lookup and gym operations alongside the workout query in `TrainingDependencies`. Supply the bundled lookup in live composition and an in-memory lookup in tests. Use the same throwing store factory for each gym operation so Settings respects the selected simulator store and can retry a failed open. Pass only the catalog operations through `TrainingTabView` to the `GymSettingsView` initializer. Keep profile reconciliation in TrainingApplication and coordinated writes in TrainingRepositories.
