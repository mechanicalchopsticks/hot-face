# Design

## Context

History export, notes and progression decisions span several views and repository projections. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Keep stable export columns, identifiers and units. Preserve the distinction between suggestions, accepted changes and performed values.

## Decisions

Map history and notes to portable values. Route suggestion lookup and acceptance through application operations backed by the current atomic repository methods. Leave file sharing and presentation formatting in the UI.

## Risks / Trade-offs

A second acceptance can duplicate a prescription change. Check the recorded outcome and balance after reopening. Compare exported files using fixed IDs and dates across locales.

## Migration Plan

Move history and export first, notes second and progression last. Use existing CSV and progression tests as rollback checks.
