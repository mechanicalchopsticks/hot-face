# Proposal

## Why

After migration, temporary bridges and diagnostic flows can obscure the intended dependency boundaries.

## What Changes

- Remove unused bridges, isolate the workout probe and organize UI tests by feature.
- Document and check module boundaries in CI.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

TrainingKit, HotFace diagnostics, HotFaceUITests, documentation and trainingkit.yml. See the [roadmap](../../refactoring-plan.md) for sequencing.
