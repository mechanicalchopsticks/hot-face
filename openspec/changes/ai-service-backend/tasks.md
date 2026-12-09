# Tasks

## 1. Foundation

- [ ] 1.1 Stage the TypeScript Worker, D1 and secret bindings. Verify local startup with fake credentials and document rollback.
- [ ] 1.2 Define the versioned adapter with synthetic one- and two-photo fixtures. Test invalid output, uncertainty and a single retry.

## 2. Integration

- [ ] 2.1 Implement authorization and consent checks. Inspect captured test requests and logs for sensitive data.
- [ ] 2.2 Implement atomic reservations and usage summaries. Test concurrent limits, duplicate IDs, timeouts and rollover with an injected clock.
- [x] 2.3 Compare OpenAI, Gemini and Anthropic. Record the aggregate measurements, limitations and initial Claude selection in design.md.
- [ ] 2.4 Integrate Claude Sonnet 5.5 behind the versioned adapter. Verify typed segments, shared palette, concurrent dispatch, out-of-order results and single-side input with synthetic fixtures.
- [ ] 2.5 Simulate partial failures, duplicate deliveries and exhausted budgets. Verify only the affected side retries, successful work survives and no automatic provider switch occurs.
- [ ] 2.6 Document production retention terms and pricing, verify Worker runtime limits and timeout reconciliation in staging and obtain production approval before enabling paid traffic.
