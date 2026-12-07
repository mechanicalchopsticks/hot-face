## Context

One administrator uses the same HotFace build as guests.

## Goals / Non-Goals

Offer private controls in Settings. Defer multiple administrators, custom quotas, charts and push notifications.

## Decisions

Keep activation and recovery reachable before authentication. Fetch privileged lists only after role validation. Require local biometric confirmation for sensitive changes and fresh server authorization. Share a newly issued link once through the system share sheet.

## Risks / Trade-offs

Stale lists can mislead. Refresh after mutations and clear privileged data on access denial. Record action, time, opaque target and outcome without link secrets.

## Migration Plan

Enable after authorization and usage APIs pass integration checks. Hide controls on rollback and preserve console recovery.

## Open Questions

Confirm the recovery experience when biometrics are unavailable.
