# Proposal

## Why

The schema reset changes which compatibility tests apply. A repeatable baseline will expose regressions during later moves.

## What Changes

- Cover recovery, command replay and stale controls through public entry points.
- Record the cost of representative operations before restructuring the package.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

TrainingRepositoryTests, HotFaceUITests and the local performance baseline. See the [roadmap](../../refactoring-plan.md) for sequencing.
