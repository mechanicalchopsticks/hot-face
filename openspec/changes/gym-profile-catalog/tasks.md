# Tasks

## 1. Authoring and packaging

- [ ] 1.1 Create default.yml, template.yml and schema.json. Verify parity with all existing inventories and eight generic types.
- [ ] 1.2 Implement validate.py and deterministic inheritance. Test list replacement, empty lists, invalid references, duplicate stations and invalid units.
- [ ] 1.3 Confirm the first gym's data and author its incremental catalog and sheet rules using verified entries only.
- [ ] 1.4 Generate bundled JSON at build time, enforce validation in CI and document adding and releasing a gym.

## 2. Local gym lifecycle

- [ ] 2.1 Persist profile identity, applied base and local overrides. Migrate a frozen prior store and reopen it to verify existing gyms stay independent.
- [ ] 2.2 Offer custom and bundled creation in Settings. Test local edits, offline lookup and import eligibility.
- [ ] 2.3 Implement linking preview, cancellation, conflict resolution and unlinking. Verify identity, routines, photos, balances and history after relinking.
- [ ] 2.4 Test version upgrades, retired machines, local conflicts, repeated launches and failed update rollback.
