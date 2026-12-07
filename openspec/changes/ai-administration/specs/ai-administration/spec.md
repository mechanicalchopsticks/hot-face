## ADDED Requirements

### Requirement: Restricted Settings
HotFace SHALL show administrative controls only to the verified administrator and require biometric confirmation for sensitive mutations. The server SHALL independently authorize every operation.

#### Scenario: A guest calls an administrative endpoint directly
- **WHEN** a guest calls an administrative endpoint directly
- **THEN** access is denied without exposing administrative data

### Requirement: Invitation management
The administrator SHALL create and share individual links, review pending invitations by private alias and expiry, and cancel pending invitations.

#### Scenario: An invitation is canceled before activation
- **WHEN** an invitation is canceled before activation
- **THEN** the list reflects cancellation and the link cannot enroll a device

### Requirement: Device management
The administrator SHALL review active devices, usage and last activity and confirm individual revocation.

#### Scenario: The owner cancels the confirmation
- **WHEN** the owner cancels the confirmation
- **THEN** the selected grant remains active

### Requirement: Monthly spending
HotFace SHALL display monthly spending, remaining budget and a warning at 80 percent of the configured budget.

#### Scenario: The budget is exhausted
- **WHEN** the budget is exhausted
- **THEN** the dashboard explains the suspension of new imports and local training remains available

### Requirement: Owner access
HotFace SHALL offer initial activation and both recovery paths without requiring an existing administrator session.

#### Scenario: The owner completes recovery on a replacement phone
- **WHEN** the owner completes recovery on a replacement phone
- **THEN** the app presents the new recovery code for safe storage and refreshes administrative access
