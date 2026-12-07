## Context

A small trial expects up to 120 imports annually.

## Goals / Non-Goals

Keep recognition replaceable. Routine editing and source attachment retention belong to routine-photo-import.

## Decisions

Deploy TypeScript on Cloudflare Workers with D1 and secret bindings. A versioned adapter validates a joint draft against the client contract. Keep gym history on device. Treat sheet text as data. Avoid proxy and diagnostic body logging.

## Risks / Trade-offs

Concurrent calls can overspend. Reserve a bounded worst-case amount atomically per attempt, settle actual charges and hold uncertain charges for reconciliation. Deduplicate request IDs without caching images. Count one logical import across retries.

## Migration Plan

Start with synthetic responses. Coordinate the existing recognition evaluation before enabling paid traffic. Disable dispatch to roll back while retaining usage records.

## Open Questions

Which model meets accuracy, retention, cost and runtime limits? Confirm billing boundaries and provider timeout reconciliation.
