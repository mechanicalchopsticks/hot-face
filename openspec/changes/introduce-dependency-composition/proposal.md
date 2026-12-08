# Proposal

## Why

Views and intents construct stores and reach shared controllers directly. This makes failure paths difficult to reproduce.

## What Changes

- Compose live dependencies at process boundaries and expose replaceable services.
- Prove the wiring through a workout read and a fake implementation.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

HotFace app startup, shared intent entry points, TrainingStorage and tests. See the [roadmap](../../refactoring-plan.md) for sequencing.
