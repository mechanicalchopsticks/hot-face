# Proposal

## Why

Routine editing loads history, writes drafts and refreshes sessions directly from views.

## What Changes

- Move routine lifecycle and cycle coordination behind application operations.
- Separate editor state from rendering while preserving localized input and snapshots.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

RoutinesView, ExerciseEditor, ManualRoutines, RoutineCycles and tests. See the [roadmap](../../refactoring-plan.md) for sequencing.
