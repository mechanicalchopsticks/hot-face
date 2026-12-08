# Tasks

## 1. Records

- [ ] 1.1 Extract history queries and export actions. Compare all five CSV files for stable headers, IDs, units and missing values in both locales.
- [ ] 1.2 Move note editing and persistence behind injected actions. Test undo, redo, deletion and reopening for the correct session.

## 2. Progression

- [ ] 2.1 Expose suggestion lookup and acceptance to workout and history consumers. Run WeightSuggestionTests and SessionProgressionTests for eligibility, edits and balance changes.
- [ ] 2.2 Verify a confirmed change appears exactly once in history and export after reopening. Check migrated views for direct store access.
