# Tasks

## 1. Manual settings

- [ ] 1.1 Inject gym queries and commands into GymSettingsModel. Verify selecting another gym archives the expected routine while linking preserves identity.
- [ ] 1.2 Route inventory and equipment edits through the shared operations. Verify overrides survive a bundled update and empty inventories survive a reopen.

## 2. Deletion and history

- [ ] 2.1 Move deletion preflight and confirmation behind application operations. Test cancel, changed references and blocked deletion without partial effects.
- [ ] 2.2 Exercise unlink and relink in Settings. Verify routine IDs, historical equipment and local loads survive without duplicate stations.
