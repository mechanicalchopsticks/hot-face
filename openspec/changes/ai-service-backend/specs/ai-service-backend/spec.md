## ADDED Requirements

### Requirement: Private dispatch
The app SHALL obtain consent before first external processing, disclose provider retention and send only sanitized photos and extraction instructions to the provider. The service SHALL check device authorization before dispatch and exclude images, routines and secrets from logs and persistent storage.

#### Scenario: Consent is declined or access is revoked
- **WHEN** consent is declined or access is revoked
- **THEN** no provider request occurs and local training remains available

### Requirement: Draft contract
The service SHALL dispatch one request per selected side to Claude Sonnet 5.5, concurrently for two sides, with the same sheet palette and extraction rules. It SHALL validate each result independently and return one versioned envelope with side identities, field evidence, available source regions and uncertainty flags. It SHALL NOT switch providers automatically. At most one automatic additional pass per logical import SHALL target only an affected side within budget.

#### Scenario: Concurrent sides
- **WHEN** the reverse finishes before the front
- **THEN** each result retains its source identity and both share one logical quota charge

#### Scenario: Partial failure
- **WHEN** one side succeeds and the other times out
- **THEN** the client retains the successful result and edits while only the failed side is eligible for retry with a distinct attempt ID

#### Scenario: Provider unavailable
- **WHEN** the chosen provider cannot process a request
- **THEN** the service reports a recoverable failure without disclosing images to a second provider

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
