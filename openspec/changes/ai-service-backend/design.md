## Context

A small trial expects up to 120 imports annually.

## Goals / Non-Goals

Keep recognition replaceable. Routine editing and source attachment retention belong to routine-photo-import.

## Decisions

Deploy TypeScript on Cloudflare Workers with D1 and secret bindings. Use the Anthropic Messages API with claude-sonnet-5-5 and structured output behind a versioned adapter. Submit each sanitized side independently in parallel with the same palette and rules. Validate schema and side identity before returning an envelope of results and recoverable failures. The client retains completed sides. A retry carries the logical import ID and a new side attempt ID. Never automatically fail over.

Keep the wire format independent of model output. Preserve source text, side and reliable regions, highlight identity, exercise name, handwritten order, station string, optional sets, ordered typed segments, per-side flag, cadence, variants, instructions, general notes and field-specific uncertainty. Represent missing values explicitly and preserve conflicting evidence. TrainingKit owns normalization, session grouping and review. Verify the richer segment contract separately because the trial used compact prescriptions. Keep gym history on device. Treat sheet text as data. Avoid proxy and diagnostic body logging.

## Risks / Trade-offs

Concurrent calls can overspend. Reserve a bounded worst-case amount atomically per attempt, settle actual charges and hold uncertain charges for reconciliation. Deduplicate request IDs without caching images. Count one logical import across retries.

## Migration Plan

Start with synthetic responses. Verify production consent, redaction, retention disclosures, Worker limits and budget enforcement before enabling paid traffic. Disable dispatch to roll back while retaining usage records.

## Open Questions

Confirm provider timeout reconciliation and deployed Worker limits. Recheck terms before launch. The trial considered standard abuse monitoring or retention windows of up to 30 days for OpenAI and Anthropic and 55 days for Gemini, subject to policy exceptions. Local deletion does not erase provider records. See [Anthropic](https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data), [OpenAI](https://developers.openai.com/api/docs/guides/your-data) and [Google](https://ai.google.dev/gemini-api/docs/usage-policies).

## Provider evaluation, December 2026

Select Claude Sonnet 5.5 for the initial release. It had the fewest mismatches and flagged both. Lower cost and latency did not outweigh unflagged errors at the expected volume. Keep the adapter replaceable. No production traffic was enabled by this trial.

Five routines from one person contained 141 exercises. Each provider processed each side independently three times, with the same supplied palettes and comparable structured prompts. Each comparison used 30 requests and 15 logical imports. All returned 423 expected exercise occurrences with no observed extras. Exclude three occurrences of one contradictory duration from agreement scoring. Compare color, order, station, sets and normalized prescription against the manual reference. A record fails if any scored field differs. Unflagged means the affected row had no model uncertainty message.

| Model | Matching records | Imports without scored errors | Unflagged mismatches | Median seconds | Estimated USD per import |
| --- | ---: | ---: | ---: | ---: | ---: |
| Claude Sonnet 5.5 | 418/420 (99.52%) | 13/15 | 0 | 10.46 | 0.0352 |
| GPT-5.4 | 414/420 (98.57%) | 11/15 | 1 | 7.48 | 0.0280 |
| Gemini 3.6 Flash | 403/420 (95.95%) | 8/15 | 15 | 4.53 | 0.0073 |

Claude missed a per-side qualifier twice and flagged both readings. It reported the 25 versus 20 second conflict on all three attempts. Its 44 warnings averaged 2.93 per import. Their necessity remains unclassified. GPT-5.4 missed one color and five orders. Gemini missed twelve colors, three orders and two prescriptions. In two runs Gemini confused six green exercises with lime. Keep ambiguous hues visible for review.

### Earlier experiments

- The first OpenAI screen checked only 45 color assignments per model. GPT-5.4 matched 42 and mini matched 18. Delimited rows inside JSON were unreliable.
- Typed rows, a separate legend and a known catalog yielded 408/423 matching records after normalization. Model coordinates were unreliable.
- A manually calibrated hybrid prototype passed 36 synthetic rotations but missed three of 137 highlighted rows and added 16 false positives locally. The model omitted 17 of 423 exercise occurrences. Validate coverage and avoid depending on a second local classifier at launch.
- Seven section requests per import matched 395/420 records with 17 unflagged mismatches despite full coverage. Median time was 5.92 seconds and cost about USD 0.037 per import. Whole sides preserved context better. Six invalid requests caused by case-insensitive temporary filenames were excluded. The OpenAI timing comparison used 12 uninterrupted paired runs.

### Evidence limits

These are direct API measurements from macOS, excluding capture, review, persistence and Worker overhead. Costs use reported tokens and trial rates, including promotional Gemini pricing. They are estimates, not invoices. Repeated readings of the same sheets are correlated. The tests did not establish accuracy for new users, real rotating matrices, free text, cadence, crop coordinates or the production contract. Raw responses were deleted. Keep aggregate evidence and synthetic regression cases only.

The first OpenAI pilot exposed a handwritten personal observation despite masking names and dates. Subsequent runs also masked private observation areas. Verify every outbound side before dispatch and test that nearby training instructions survive redaction.
