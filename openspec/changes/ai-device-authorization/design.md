## Context

A single owner invites a small group without accounts.

## Goals / Non-Goals

Restrict remote AI only. Keep local data independent of device grants.

## Decisions

Store token digests and public keys in D1. Bind the grant to a device key protected by Keychain. Verify fresh signed challenges and App Attest evidence server-side. Check current role on every privileged operation. Redeem tokens with a conditional atomic write.

## Risks / Trade-offs

Link previews can consume naive invitations. Require explicit confirmation. Rate-limit redemption and exclude tokens from logs. Recovery rotates authority in one transaction and invalidates outstanding administrator sessions.

## Migration Plan

Provision the first code through trusted deployment tooling. Document a privileged Cloudflare console procedure issuing a temporary single-use recovery code. Disable redemption on rollback without restoring consumed codes.

## Open Questions

Define the unsupported App Attest device policy before rollout.
