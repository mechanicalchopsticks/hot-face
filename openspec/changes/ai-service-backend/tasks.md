# Tasks

## 1. Foundation

- [ ] 1.1 Stage the TypeScript Worker, D1 and secret bindings. Verify local startup with fake credentials and document rollback.
- [ ] 1.2 Define the versioned adapter with synthetic one- and two-photo fixtures. Test invalid output, uncertainty and a single retry.

## 2. Integration

- [ ] 2.1 Implement authorization and consent checks. Inspect captured test requests and logs for sensitive data.
- [ ] 2.2 Implement atomic reservations and usage summaries. Test concurrent limits, duplicate IDs, timeouts and rollover with an injected clock.
- [ ] 2.3 Coordinate the routine-photo-import evaluation of OpenAI, Gemini and Claude. Record accuracy, retention, latency, runtime limits and cost before provider approval.
- [ ] 2.4 Connect the approved adapter only after paid processing approval. Test offline fallback and reconciliation with simulated failures.
