# Proposal

## Why

TrainingTabView and WorkoutSessionView each manage rendering, reloads and service effects.

## What Changes

- Introduce observable models for the Train tab and active workout.
- Move command handling, refresh and errors behind model actions.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

TrainingTabView, WorkoutSessionView, related sheets and UI tests. See the [roadmap](../../refactoring-plan.md) for sequencing.
