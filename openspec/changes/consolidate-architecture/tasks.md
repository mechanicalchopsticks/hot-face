# Tasks

## 1. Cleanup

- [ ] 1.1 Audit app, package and extension references before removing temporary bridges. Verify all targets compile and migrated views have no direct store calls.
- [ ] 1.2 Isolate probe UI while preserving production delegate registration. Smoke-test normal startup and the -workout-probe launch argument.

## 2. Enforcement

- [ ] 2.1 Split RoutineEditorUITests by feature. Compare discovered cases before and after and run the simulator suite.
- [ ] 2.2 Document allowed module edges and add a focused CI check. Demonstrate rejection of a forbidden import in a temporary fixture and success on the repository.
- [ ] 2.3 Run the package tests, strict Swift lint and app and extension builds. Record any remaining physical-device checks in the plan.
