# Design

## Context

Five cumulative schemas distribute the current models across five namespaces. Personal development can start from a clean store before gym profiles add more state. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep one mutable personal-development baseline. Exclude backup formats, catalog versions and external activity payloads from the reset.

## Decisions

Register all 13 current models together in a new TrainingSchemaV1 and split model declarations by entity. Move the trainingDirectory initializer out of V4. A single registry avoids accumulating aliases. Keep shared group URLs, the lock, fresh contexts, uniqueness and one-save receipts. Seed inventory on creation so missing rows no longer trigger pre-V4 transfers.

## Risks / Trade-offs

An old V1 label can be mistaken for the new format. Document the cutoff, preserve original fixtures outside active legacy tests and test a frozen pre-change store for safe handling. Never delete on open failure.

## Migration Plan

First narrow the repository compatibility guidance to this explicit development reset. Use a clean test installation. Preserve originals for rollback with their matching build. Resume frozen upgrade testing before distributing to other users.
