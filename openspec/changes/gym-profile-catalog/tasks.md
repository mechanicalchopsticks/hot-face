# Tasks

## 1. Authoring and packaging

Can run in parallel with the [foundation changes](../../refactoring-plan.md).

- [ ] 1.1 Create default.yml, template.yml and schema.json. Verify parity with all existing inventories and eight generic types.
- [ ] 1.2 Implement validate.py and deterministic inheritance. Test list replacement, empty lists, invalid references, duplicate stations and invalid units.
- [ ] 1.3 Confirm the first gym's data and author its incremental catalog and sheet rules using verified entries only.
- [ ] 1.4 Generate bundled JSON at build time, enforce validation in CI and document adding and releasing a gym.

## 2. Local gym lifecycle

Start section 2 after section 1 and the foundation changes through `introduce-dependency-composition`.

- [ ] 2.1 Inject profile lookup and gym storage into TrainingApplication. Persist profile identity, applied version and base values, local overrides, removals and ID mappings in the consolidated schema. Reopen a current-format disk store with a same-name custom gym and verify it remains independent until explicitly linked.
- [ ] 2.2 Offer custom and bundled creation in Settings. Test local edits, offline lookup and import eligibility.
- [ ] 2.3 Implement linking preview, cancellation, conflict resolution and unlinking. Verify identity, routines, photos, balances and history after relinking.
- [ ] 2.4 Test a bundled profile upgrade across two versions, retired machines, local conflicts, stale previews, repeated launches and failed update rollback after reopening.
