# Design

## Context

Routine editing loads history, writes drafts and refreshes sessions directly from views. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep draft edits cancellable. Preserve cycle and archived-routine behavior and the identity of running sessions.

## Decisions

Separate RoutinesModel and editor draft state. Application operations load gym history, save, activate, archive and advance cycles. Preserve repository validation and the existing boundary between editing a routine and adjusting a live session.

## Risks / Trade-offs

Draft state may leak across changes of gym or routine. Bind drafts to stable IDs and reload after explicit saves. Keep user-entered text verbatim.

## Migration Plan

Move list operations before editors and cycle actions. Check both locales and reopen the store after edits. Revert by flow if snapshots diverge.
