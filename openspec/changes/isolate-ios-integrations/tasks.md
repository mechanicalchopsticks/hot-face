# Tasks

## 1. Platform boundaries

- [x] 1.1 Inject activity publication and HealthKit lifecycle ports. Test denied authorization and repeated start, hide and end with fakes.
- [x] 1.2 Isolate audio and notification scheduling. Test cancellation, foreground deduplication and expired countdown suppression.

## 2. Device integration

- [x] 2.1 Build package, app and extension. Verify intent declarations and the audio delegate remain in their required targets.
- [ ] 2.2 On iPhone, test locked start, pause, resume and completion, then foreground recovery and denied permissions. Record device, OS and observed cues.
