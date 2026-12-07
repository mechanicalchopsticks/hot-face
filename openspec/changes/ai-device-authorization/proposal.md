## Why

Invited testers need revocable AI access without accounts or online training dependencies.

## What Changes

- Bind single-use invitations to devices and support administrator bootstrap and recovery.

## Capabilities

### New Capabilities

- `ai-device-authorization`: Bind single-use invitations to devices and support administrator bootstrap and recovery.

### Modified Capabilities

None.

## Impact

HotFace and the shared Worker use D1 for grants. ai-administration manages them and ai-service-backend enforces them.
