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
- Make catalog linking the first complete TrainingApplication workflow. Inject offline profile lookup and a narrow gym persistence contract at the app entry point. Settings presents the preview and sends confirmed choices. TrainingRepositories rechecks the current gym against the preview under the shared lock and commits the entire merge once. A stale preview requires a fresh review.
- Store the applied base version and field values alongside local changes and removal markers. Compare old base, incoming base and local values to distinguish edits from inherited values. Map catalog IDs to existing local IDs. Preview ambiguous station matches before applying a single transaction.
- On unlink, materialize the effective catalog locally and remove update eligibility. Retain mappings for later reconciliation.

## Risks / Trade-offs

Station reuse can associate unrelated machines. Require review for conflicting identities. Preserve removed records for historical reads and suppress duplicate updates on reopen.

## Migration Plan

Use the consolidated development schema. Create an independent gym in the current format, close and reopen the store and require explicit linking even when its name matches a profile. Historical development store migration is outside this change. Profile versions remain independent of schema versions. Apply a newer bundled profile to a linked gym, roll back failed merges atomically and retain the last usable catalog.

## First release

Power House Zaragoza starts with three selectorized stations confirmed by the owner. Station 14 is knee extension, 15 is seated leg curl and 16 is lying leg curl. Each has 5–130 kg in 5 kg increments. The local reference sheets confirm the station column and exercise aliases. Use the per-sheet legend and review conventions from routine-photo-import. The shared inventories remain editable generic defaults. Add further stations only when verified.

The optional catalog data on a gym holds the applied profile, link status, local UUID mappings and retired IDs. The existing editable equipment and inventories are the effective local values. A mapped UUID absent from that equipment is a removal marker. Unlinking retains those values and mappings and disables profile updates and import eligibility. An unchanged station with a confirmed mapping keeps that identity even if another local item shares the station number.
