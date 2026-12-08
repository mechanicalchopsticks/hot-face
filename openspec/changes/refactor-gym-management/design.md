# Design

## Context

Manual gym operations still require the same identity and transaction rules as linked profiles. See the [refactoring plan](../../refactoring-plan.md) for prerequisites.

## Goals / Non-Goals

Preserve independent gyms and linked profiles. Keep YAML processing outside manual editing.

## Decisions

Use GymSettingsModel with catalog operations plus explicit selection, inventory, deletion and equipment commands. Preserve existing deletion preflight and revalidate on write. A link updates the same gym while selection retains its routine archival rules.

## Risks / Trade-offs

Replacing local IDs can break history. Test retired equipment, deletion restrictions and link cycles against stored references. Preserve local overrides on profile refresh.

## Migration Plan

Migrate manual editing before selection and destructive actions. Reuse catalog mappings and keep one inventory source per gym. Revert manual paths independently of profile resources.
