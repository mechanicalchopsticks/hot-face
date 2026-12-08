# Proposal

## Why

Manual gym operations still require the same identity and transaction rules as linked profiles.

## What Changes

- Route manual gym, inventory and equipment actions through the application layer.
- Reuse catalog reconciliation and separate gym selection from linking.

## Capabilities

### New Capabilities

None. This change preserves existing product requirements.

### Modified Capabilities

None.

## Impact

GymSettingsView, EquipmentEditor, GymProfiles and catalog integration. See the [roadmap](../../refactoring-plan.md) for sequencing.
