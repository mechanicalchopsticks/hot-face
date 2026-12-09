# Proposal

## Why

Transcribing a sheet is slow. A gym-aware draft should be ready to train after reviewing only exceptions.

## What Changes

- Analyze each side independently, group sessions by highlight color for the first gym and suggest their order from the sheet.
- Group related exceptions, keep every field editable and block saving only for unresolved requirements.
- Resolve equipment, grouping, defaults and historical loads using the linked gym.
- Create, append or replace days safely and retain source images with optional backup inclusion.

## Capabilities

### New Capabilities

- `routine-photo-import`: Review and commit photo drafts with gym-specific rules and source retention.

### Modified Capabilities

None. Automatic matching applies only to photo drafts. Manual history suggestions remain unchanged.

## Impact

Depends on `gym-profile-catalog`, the routine editor and session history. Coordinate attachment backup with `private-backup-restore`. Use the versioned ai-service-backend contract. TrainingKit owns interpretation and validation.
