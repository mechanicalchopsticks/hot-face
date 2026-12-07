# Design

## Context

The manual editor suggests loads by name. Photo import needs stricter matching and must respect the linked gym's conventions.

## Goals / Non-Goals

**Goals** Minimize review effort, preserve evidence and protect training history.

**Non-Goals** Choosing a recognition engine, estimating loads or changing manual suggestions.

## Decisions

- Gate entry, analysis and commit on an eligible link and absence of any open session. Recheck the gym and destination at commit to handle stale drafts.
- Keep image references, regions, raw text, interpreted values and uncertainty per field. Resolve legends per sheet across both sides. Preserve corrections separately so changing day selection does not discard work. Keep unresolved day assignments visible.
- Use the effective catalog for station and alias lookup. For the first gym, read MAQ as station, inherit sets and rests from settings and show printed sets as an optional override. Use only performed history for loads. Compare the last matching set's prescription with the imported repetition segments. Flag changes or unavailable weights without silent rounding.
- Keep ordered rounds separate from visual muscle groups. Reuse superset timing where compatible and retain explicit circuit instructions. Show the relevant image crop alongside each exception.
- Stage selected days in the existing editor. Commit routine edits and attachment references together. Preserve completed status independently of the new prescription until cycle reset or explicit reactivation. Never rewrite session snapshots.
- Store originals in local app storage by routine with stable attachment IDs. Stage files before commit and clean up failed writes. Include attachments by default in versioned backups. Restore omitted attachments as absent without dangling references.

## Risks / Trade-offs

Recognition may fail or require connectivity. Retain inputs and edits for retry. Keep photos out of logs and public fixtures. If remote processing is chosen, review retention, authentication, cost and consent before paid use. Keep provider secrets outside the client.

## Migration Plan

Prototype with synthetic drafts, then evaluate authorized local samples rutina1 and rutina3. Existing routines and older backups start without attachments. Verify recovery after reopening and offline training.

## Open Questions

Recognition architecture and provider selection remain pending the separate discussion.
