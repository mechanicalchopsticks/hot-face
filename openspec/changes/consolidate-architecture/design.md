# Design

## Context

After migration, temporary bridges and diagnostic flows can obscure the intended dependency boundaries. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Preserve the diagnostic launch path and production audio delegate responsibilities. Keep changes limited to cleanup and enforcement.

## Decisions

Separate HoldAudioProbe UI from live delegate setup. Split RoutineEditorUITests by workflow while retaining shared launch helpers. Check package dependency edges and migrated view imports with a focused CI check instead of banning all platform imports.

## Risks / Trade-offs

A broad cleanup can drop test discovery or extension membership. Compare discovered tests, schemes and both app launch paths before and after.

## Migration Plan

Remove temporary bridges only after a caller search. Enable checks after the tree passes locally. Revert individual checks if they reject supported target-specific code.
