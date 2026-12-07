## ADDED Requirements

### Requirement: Single-use enrollment
The service SHALL redeem an individual invitation for one device only after explicit confirmation within seven days. It SHALL reject canceled links and enforce a configurable initial limit of ten active devices.

#### Scenario: Two devices confirm the same invitation concurrently
- **WHEN** two devices confirm the same invitation concurrently
- **THEN** only one grant is issued

### Requirement: Remote access
The service SHALL verify device proof and an active grant on every AI request without user accounts. Grants SHALL remain valid until revoked. Replacement SHALL require revocation and a new invitation.

#### Scenario: A revoked device attempts recognition
- **WHEN** a revoked device attempts recognition
- **THEN** remote access is denied while local routines and history remain accessible

### Requirement: Administrator bootstrap
The service SHALL accept a deployment-generated single-use code for 24 hours to bind the first administrator and issue a separate recovery code.

#### Scenario: A second activation attempts to reuse the code
- **WHEN** a second activation attempts to reuse the code
- **THEN** the original administrator remains the only administrator

### Requirement: Administrator recovery
The service SHALL support recovery by independent code or trusted Cloudflare console intervention. Either path SHALL rotate recovery credentials, invalidate previous administrator access and preserve guest grants, pending invitations and usage records.

#### Scenario: The owner loses both phone and recovery code
- **WHEN** the owner loses both phone and recovery code
- **THEN** console recovery binds the replacement and old credentials fail
