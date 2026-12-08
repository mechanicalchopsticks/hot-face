# Frozen repository fixtures

Always copy stores to a temporary directory before opening them. Preserve the original bytes.

| Fixture | Coverage |
| --- | --- |
| before-gym-catalog.store | Created with 53a3159 before adding optional catalog data. A custom Power House Zaragoza gym with no fixed bars and a checkpointed WAL. |
| development-v5.store | Last development schema before consolidation, generated with commit 4d09db5 on macOS using createGym("Frozen V5") and saveInventory([], for: .plates, in: gym.id). The WAL was empty at capture. |
| active-gym-v4.store | Active gym, equipment and deletion references |
| shared-equipment-v3.store | Shared equipment, explicit set counts and historical snapshots |
| closed-session-v2.store | Closed workout, command receipts and notes |
| before-one-sided-changes.store | Historical prescription changes and equipment identity |
| equipment-v2.json | Equipment before station support |
| free-text-groups.json | Routine groups |
| pre-band-color.json | Band prescriptions |
| pre-failure-segment.json | Exercise segments |
| pre-session-timer.json | Session without a timer |
| before-hold-timing.json | Hold timing |
| before-remaining-superset-rounds.json | Superset rounds |
| before-reorder-drag-selection.json | Exercise ordering |
| before-timer-cancellation-activity.json | Live Activity state |
| before-timer-cancellation-session.json | Session timer state |

Historical store migrations are outside the personal-development baseline. Encoded payloads retain their compatibility tests. Add new fixtures separately.
