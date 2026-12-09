# Design

## Context

The manual editor suggests loads by name. Photo import needs stricter matching and must respect the linked gym's conventions.

## Goals / Non-Goals

**Goals** Minimize review effort, preserve evidence and protect training history.

**Non-Goals** Operating provider infrastructure, estimating loads or changing manual suggestions.

## Decisions

- Gate entry, analysis and commit on an eligible link and absence of any open session. Recheck the gym and destination at commit to handle stale drafts.
- Keep image references, regions, raw text, interpreted values and uncertainty per field. Resolve legends per sheet across both sides. Preserve corrections separately so changing day selection does not discard work. Keep unresolved day assignments visible.
- Use the effective catalog for station and alias lookup. For the first gym, read MAQ as station, inherit sets and rests from settings and show printed sets as an optional override. Use only performed history for loads. Compare the last matching set's prescription with the imported repetition segments. Flag changes or unavailable weights without silent rounding.
- Keep ordered rounds separate from visual muscle groups. Reuse superset timing where compatible and retain explicit circuit instructions. Show a verified source crop when available or the zoomable side when localization is uncertain.
- Stage selected days in the existing editor. Commit routine edits and attachment references together. Preserve completed status independently of the new prescription until cycle reset or explicit reactivation. Never rewrite session snapshots.
- Store originals in local app storage by routine with stable attachment IDs. Stage files before commit and clean up failed writes. Include attachments by default in versioned backups. Restore omitted attachments as absent without dangling references.

## Risks / Trade-offs

Recognition may fail or require connectivity. Retain inputs and edits for retry. Keep photos out of logs and public fixtures. Review retention, authentication, cost and consent before paid use. Keep provider secrets outside the client.

## Migration Plan

Prototype with synthetic drafts. Use the provider comparison in ../ai-service-backend/design.md as the baseline. Existing routines and older backups start without attachments. Verify recovery after reopening and offline training.

## Color and review decisions

For Power House Zaragoza, interpret the linked profile’s perSheet legend locally. Scan each row left to right, top to bottom. Keep the first swatch of each distinct color, skipping blanks. Pass the same palette to both requests. Claude identifies row colors. Defer a second local row classifier until independent samples justify it. Keep unknown or indistinguishable colors unresolved. A partial sheet cannot establish missing legend entries.

Use a stable routine day ID, a separate original swatch and an editable name and position. Localize the initial color name once. Never key history by a translated label, RGB value or column. Use the existing cycle engine without calendar scheduling. Preserve original local attachments separately from temporary sanitized copies. Check image quality, correct perspective, strip metadata, mask personal fields and private observations, and let users check the outgoing copies. Preserve training instructions. If safe separation fails, require adjustment before upload.

TrainingKit reconciles both sides, validates coverage and order within each color, respects explicit rounds and checks contradictions before normalizing values. Keep field evidence distinct from user corrections. Group issues only when one decision resolves them all. Count remaining decisions for selected sessions and retain individual review. Defer learning reusable aliases to a later gym-scoped change. Never carry forward a previous sheet’s colors, order or prescriptions.

## Validation targets

Target complete exercise coverage, at least 99% agreement on evaluated records, zero missed critical issues, at most two necessary review decisions per import, recognition under 20 seconds, capture through save under 60 seconds and cost under USD 0.10 per import. Measure raw warnings separately from necessary decisions. Validate on independently authorized sheets from other users with rotating legends, more than four colors, difficult lighting and perspective. Include free text, cadence and crop accuracy in the next review.
