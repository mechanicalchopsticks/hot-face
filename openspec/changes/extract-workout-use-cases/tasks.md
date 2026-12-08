# Tasks

## 1. Workout operations

- [ ] 1.1 Implement start and load with a supplied clock. Test one open session and recovery of its original prescription.
- [ ] 1.2 Route set logging, rest and timer commands through shared operations. Test replay, conflicting IDs and stale revisions across two store instances.

## 2. Implement adjustments, finish and discard. Verify partial history, retained ratings and discard semantics after reopening.

- [ ] 2.1 Caller parity
- [ ] 2.2 Route app actions and SessionControlIntent through the same operations. Verify stale intent errors, refresh after failure and the preparation boundary on a locked phone.
- [ ] 2.3 Inject persistence failure and confirm no partial write or success effect. Retry a committed command and verify exactly one receipt and set.
