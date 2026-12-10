# TrainingKit architecture

Run `python3 TrainingKit/Checks/architecture.py` from the repository root with Xcode selected. CI checks declared production dependencies in the SwiftPM manifest and imports in source files, including conditional imports. The check parses Swift with the selected Xcode toolchain so comments and string contents do not count as imports or storage references. Tests may import the modules they exercise.

| Module | Allowed direct TrainingKit dependencies | Responsibility |
| --- | --- | --- |
| TrainingDomain | None | Workout rules, commands, timelines and encoded domain values |
| TrainingApplication | TrainingDomain | Operations, value snapshots and contracts for storage and effects |
| TrainingRepositories | TrainingApplication, TrainingDomain | SwiftData models, coordinated reads and atomic writes |
| TrainingAdapters | TrainingApplication, TrainingDomain | Service lifecycles and scheduling through injected platform services |
| TrainingInterface | TrainingDomain | Reusable SwiftUI components and localized formatting |
| TrainingPresentation | TrainingApplication, TrainingDomain, TrainingRepositories | Observable feature models. The workout models still use coordinated repository reads for routines and session summaries. |

SwiftData belongs in TrainingRepositories and SwiftUI in TrainingInterface within the package. HotFace and its extension own platform entry points. The app and App Intents construct operations through TrainingDependencies. Feature views receive operations and presentation models and must not open the store. The shared composition root and storage probe have legitimate repository access. Storage timing, frozen payloads, command receipts and the coordinated store remain unchanged.

The app always registers HoldAudioDelegate for foreground audio, notifications, Live Activities and HealthKit callbacks. Only the root view changes with `-workout-probe`. The diagnostic view and its hold controls compile in the app target only.

HotFaceUITests groups cases by feature. WorkoutUITestCase holds shared launch and interaction helpers and contains no test methods. Run the HotFaceUITests scheme on an iPhone simulator to include all suites.
