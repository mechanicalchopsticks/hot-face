# Design

## Context

OpenWorkout mixes a value projection with SwiftData access. Catalog workflows need a place for orchestration independent of storage. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep TrainingDomain and TrainingInterface independent of persistence. Defer command orchestration until the catalog proves the boundary.

## Decisions

TrainingApplication depends on TrainingDomain. TrainingRepositories implements its narrow contracts. Move portable OpenWorkout values, cues and command outcomes only where signatures require them. Construct them from records in the repository. Reserve catalog-specific operations for gym-profile-catalog.

## Risks / Trade-offs

Moving nested values can expose storage types or change encoding. Compile every consumer and compare frozen payloads. Keep SessionCommand and WorkoutTimeline in the domain.

## Migration Plan

Add the target to the product, migrate imports together and keep temporary forwarding APIs only for identified callers. Roll back package and caller edits together.
