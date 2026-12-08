# Tasks

## 1. Train tab

- [ ] 1.1 Extract TrainingFeatureModel and verify initial load, start, resume and selection errors using injected operations.
- [ ] 1.2 Move close, finish and discard coordination out of TrainingTabView. Verify only close leaves the session resumable.

## 2. Active session

- [ ] 2.1 Extract WorkoutSessionModel and test reload, expired rest, stale responses and summary transition with a controlled clock.
- [ ] 2.2 Migrate related sheets and actions. Check for direct store opening in migrated views and run the Train and active workout UI flows in English and Spanish.
