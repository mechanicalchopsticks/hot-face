# Tasks

## 1. Package boundary

- [ ] 1.1 Add TrainingApplication and TrainingApplicationTests to Package.swift. Verify the application target depends only on TrainingDomain and builds independently.
- [ ] 1.2 Extract portable workout projections and command outcomes from persistence. Run snapshot and activity payload fixtures and compile all consumers.

## 2. Repository adaptation

- [ ] 2.1 Define narrow workout read and command contracts. Test success and failure using in-memory fakes with no SwiftData import.
- [ ] 2.2 Adapt CoordinatedModelStore and verify a real write and reopened read through the contracts. Build HotFace and its extension.
