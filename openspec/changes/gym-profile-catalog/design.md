# Design

## Context

Gym selection archives routines. Linking must instead enrich the existing gym in place.

## Goals / Non-Goals

**Goals** Preserve gym identity, support editable source files and keep catalog lookup offline.

**Non-Goals** Remote catalog distribution and runtime YAML editing.

## Decisions

- Maintain GymProfiles/profiles/default.yml, one file per named gym, template.yml, schema.json and validate.py. Compile resolved JSON resources to keep YAML parsing out of the app. Exclude the template from distribution.
- Resolve only extends: default. Merge nested maps by key and replace lists wholesale, including empty lists. Require independent identity, name and version. Rebuild affected profiles when defaults change.
- Separate stable machine IDs from station strings and display names. Exercises reference compatible stations or equipment types. Resolve aliases within a gym and preserve ambiguous candidates.
- Store the applied base version and field values alongside local changes and removal markers. Compare old base, incoming base and local values to distinguish edits from inherited values. Map catalog IDs to existing local IDs. Preview ambiguous station matches before applying a single transaction.
- On unlink, materialize the effective catalog locally and remove update eligibility. Retain mappings for later reconciliation.

## Risks / Trade-offs

Station reuse can associate unrelated machines. Require review for conflicting identities. Preserve removed records for historical reads and suppress duplicate updates on reopen.

## Migration Plan

Treat existing gyms as independent until explicitly linked. Test migration from frozen stores. Roll back failed merges atomically and retain the last usable catalog.

## Open Questions

Confirm the first gym's actual station list, names, load inventories and sheet examples before shipping.
