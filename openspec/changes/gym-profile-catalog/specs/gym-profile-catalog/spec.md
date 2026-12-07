# Spec Delta

## Purpose

Provide versioned gym catalogs while preserving independent local training data.

## ADDED Requirements

### Requirement: Bundled profiles
The build SHALL resolve YAML profiles extending default.yml, inherit omitted keys, replace explicit values and lists, and ship validated resources through app updates.

#### Scenario: Inventory override
- **WHEN** a gym replaces one weight list and clears another with []
- **THEN** both overrides apply and other inventories remain inherited

### Requirement: Validation
The validation script and CI SHALL reject missing required fields, duplicate IDs or stations, invalid inheritance, units, weights, equipment combinations, import rules and broken references.

#### Scenario: Unknown inventory
- **WHEN** a machine names a missing inventory
- **THEN** validation identifies the profile and field and prevents packaging

### Requirement: Progressive catalog
Profiles SHALL support named numbered machines, typed weight inventories, sheet conventions, exercise aliases, variants and compatible machines or equipment types.

#### Scenario: Incomplete coverage
- **WHEN** a valid machine has no cataloged exercises yet
- **THEN** the profile remains usable and the machine is selectable

### Requirement: Gym creation
Settings SHALL offer bundled gyms and independent custom gyms. Custom gyms SHALL retain manual workflows and hide photo import.

#### Scenario: Default seed
- **WHEN** a custom gym is created
- **THEN** it receives the current generic inventories and eight generic equipment types once, without a profile subscription

### Requirement: Reversible linking
Users SHALL be able to link and unlink in place while preserving gym identity, active and archived routines, history, progression balances, photos and local customizations.

#### Scenario: Link existing gym
- **WHEN** the user selects a profile
- **THEN** the app previews conflicts, maps confirmed matches without duplicates, adds missing entries on confirmation and enables supported photo import

#### Scenario: Unlink
- **WHEN** the user removes the link
- **THEN** the complete effective catalog remains editable and future profile updates and photo import stop

### Requirement: Version reconciliation
Linked gyms SHALL support local edits over a read-only base and automatically apply additions and corrections to untouched fields.

#### Scenario: Local conflict
- **WHEN** an update changes a locally edited weight list
- **THEN** the local list remains active and differences are available for review

#### Scenario: Retired machine
- **WHEN** the profile retires a station
- **THEN** it becomes unavailable for new assignments and historical references remain readable
