# Proposal

## Why

Transcribing a sheet is slow. A gym-aware draft should be ready to train after reviewing only exceptions.

## What Changes

- Analyze one or two photos, select days and edit any field.
- Resolve equipment, grouping, defaults and historical loads using the linked gym.
- Create, append or replace days safely and retain source images with optional backup inclusion.

## Capabilities

### New Capabilities

- `routine-photo-import`: Review and commit photo drafts with gym-specific rules and source retention.

### Modified Capabilities

None. Automatic matching applies only to photo drafts. Manual history suggestions remain unchanged.

## Impact

Depends on `gym-profile-catalog`, the routine editor and session history. Coordinate attachment backup with `private-backup-restore`. Recognition technology remains open.
