# Proposal

## Why

Station numbers, available loads and exercise names vary by gym. A bundled catalog can describe each gym's sheets while keeping existing personal gyms usable.

## What Changes

- Ship validated YAML profiles with a shared default, a template and a first gym catalog.
- Support incremental exercise coverage, local edits, reversible linking and versioned updates.
- Expose photo import eligibility and sheet conventions to the importer.

## Capabilities

### New Capabilities

- `gym-profile-catalog`: Package profiles and reconcile them with personal gym data.

### Modified Capabilities

None. Existing manual equipment and gym selection behavior remains available.

## Impact

See the [refactoring plan](../../refactoring-plan.md). Authoring and packaging can proceed immediately. Local integration uses the consolidated store, TrainingApplication and injected dependencies. This affects build resources, CI, TrainingKit storage and Settings. New bundled gyms require an app release.
