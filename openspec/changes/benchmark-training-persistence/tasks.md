# Tasks

## 1. Measurements

- [ ] 1.1 Repeat the baseline workload on matching data and build settings. Record sample counts, median and p95 for each operation and environment.
- [ ] 1.2 Measure lock wait, container construction and operation duration separately. Compare with uninstrumented runs and verify final set and receipt counts.

## 2. Decision

- [ ] 2.1 Publish the comparison, variability and reproduction steps. Identify any measured bottleneck or explicitly recommend keeping fresh contexts.
- [ ] 2.2 If warranted, document a separate experiment with rollback and concurrent recovery checks. Verify this benchmark leaves production storage behavior unchanged.
