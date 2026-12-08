# Tasks

## 1. Composition roots

- [ ] 1.1 Introduce explicit live and test factories for the clock and store. Test injected open failure and verify simulator store IDs stay isolated.
- [ ] 1.2 Wire the app and intent entry points independently. Verify both resolve the same production directory and lock without sharing in-memory state.

## 2. First consumer

- [ ] 2.1 Inject the open-workout query into a Train consumer. Verify empty, loaded and failed states with fakes and no platform services.
- [ ] 2.2 Verify the simulator relaunch path recovers the seeded workout. Document how Settings receives catalog dependencies.
