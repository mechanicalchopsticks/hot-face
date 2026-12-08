# Tasks

## 1. Compatibility boundary

- [x] 1.1 Document the personal-development cutoff in AGENTS.md and the setup guide. Inventory store and JSON fixtures, preserve originals and freeze a pre-change V5 store before editing models.
- [x] 1.2 Test an unreadable store and a frozen prior store through the public opener. Verify a failure reports an error without deleting or replacing data. Preserve readable data when opening succeeds.

## 2. Single baseline

- [x] 2.1 Consolidate all 13 models, initializer and callers into one versioned schema. Build app and extension and verify there are no V2–V5 type references.
- [x] 2.2 Seed inventories explicitly and remove pre-V4 transfers. Verify an edited or intentionally empty inventory stays unchanged after reopening.
- [x] 2.3 Retire only obsolete store migration assertions. Replace the V2 receipt test with current-format closed-session replay and verify concurrent writes and existing encoded fixtures.
- [x] 2.4 On a clean simulator, create a gym, routine and workout offline. Reopen after a set and verify exactly one record. Repeat with a locked control on iPhone.
