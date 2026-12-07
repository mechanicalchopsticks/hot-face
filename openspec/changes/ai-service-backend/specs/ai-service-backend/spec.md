## ADDED Requirements

### Requirement: Private dispatch
The app SHALL obtain consent before first external processing, disclose provider retention and send only sanitized photos and extraction instructions to the provider. The service SHALL check device authorization before dispatch and exclude images, routines and secrets from logs and persistent storage.

#### Scenario: Consent is declined or access is revoked
- **WHEN** consent is declined or access is revoked
- **THEN** no provider request occurs and local training remains available

### Requirement: Draft contract
The service SHALL process one or two photos jointly and return a validated versioned draft with source regions and uncertainty flags. It SHALL allow at most one automatic additional pass for ambiguity or transient failure within budget.

#### Scenario: The final response violates the schema
- **WHEN** the final response violates the schema
- **THEN** the client receives a recoverable error without losing edits

### Requirement: Usage limits
The service SHALL enforce configurable defaults of three daily and five monthly imports per device and USD 5 monthly globally. It SHALL reserve costs before dispatch and report date, status, duration and cost per import.

#### Scenario: Two requests compete for the remaining budget
- **WHEN** two requests compete for the remaining budget
- **THEN** only requests covered by the remaining funds proceed

### Requirement: Retry accounting
The service SHALL count a logical import once and account for every billed attempt.

#### Scenario: A client repeats a request identifier
- **WHEN** a client repeats a request identifier
- **THEN** the duplicate causes no additional provider call or quota charge
