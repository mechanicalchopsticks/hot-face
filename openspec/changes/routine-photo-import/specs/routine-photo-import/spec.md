## Purpose

Turn one or both sides of a paper workout sheet into an editable routine draft while exposing uncertain interpretations before anything is saved.

## ADDED Requirements

### Requirement: Consolidation of selected photos
The app SHALL combine printed text, handwriting, colors, and numbering from one or two selected photos into one draft. Import SHALL be allowed to require a connection without blocking training.

#### Scenario: A day spans both sides
- **WHEN** a day's exercises appear across both photos
- **THEN** the draft groups them under the same day and orders them using the handwritten numbering

### Requirement: Color-defined sessions
For the first gym, the importer SHALL use distinct highlight colors across selected sides as session identities within the sheet. It SHALL suggest session order by first occurrence in the legend, reading left to right and top to bottom, ignoring blanks and repeats. It SHALL use handwritten order within each color and retain regular routine cycles independent of attendance dates.

#### Scenario: Rotating legend
- **WHEN** pink occurs in columns 1 and 5, then 2 and 6, then 3 and 7, then 4 on successive rows
- **THEN** pink creates one session in first position and all pink exercises from both sides belong to it

#### Scenario: Variable palette
- **WHEN** six distinct colors occur with blank cells and repeated colors
- **THEN** six sessions follow first appearance without creating rest days or calendar events

### Requirement: Editable color names
Each imported color session SHALL initially use the localized color name and display the original swatch independently of its editable name, stable identity and order. Manual day naming SHALL remain unchanged.

#### Scenario: Rename and reopen
- **WHEN** the user renames a pink session and changes its position, saves and reopens it
- **THEN** its new name, original pink indicator, identity, exercise associations and chosen order persist

### Requirement: Review before saving
The app SHALL make all imported fields editable and flag uncertain text, crossed-out data, missing order, and unassigned days before saving. It SHALL not invent loads or interpret a station label as a load.

#### Scenario: Crossed-out station
- **WHEN** a station label is crossed out or illegible
- **THEN** the draft flags the station for review instead of silently copying a value from another sheet

#### Scenario: Day known but order missing
- **WHEN** an exercise has a day color but no number
- **THEN** the draft assigns its day and leaves its order for review

### Requirement: Gym-specific abdominal convention
For the gym associated with the sample sheets, the app SHALL tentatively assign abdominal exercises without a day to the first session in legend order and require confirmation. An explicit day SHALL take priority, and the convention SHALL not apply to other gyms by default.

#### Scenario: Missing color on abdominal work
- **WHEN** an abdominal exercise has no day color in that gym
- **THEN** the draft includes it as a first-session candidate marked for confirmation

### Requirement: Faithful prescriptions
The app SHALL distinguish seconds, per-side repetitions, and combined segments, and SHALL preserve variants and instructions for review. It SHALL present ambiguous general notes without inventing their distribution.

#### Scenario: Mixed prescription formats
- **WHEN** the sheet contains a duration, per-side repetitions, and a 7+7+7 segment
- **THEN** the draft preserves the three forms and their instructions separately

#### Scenario: General cardio note
- **WHEN** the sheet says to do at least 15 minutes of cardio every day
- **THEN** the draft presents that instruction for review across days without inventing equipment or session position

### Requirement: Eligibility and capture
The app SHALL hide import for custom gyms and block import for any open workout, including paused workouts. Users SHALL be able to mix camera and gallery, zoom and replace either side independently before explicit analysis.

#### Scenario: Single side
- **WHEN** one photo is selected
- **THEN** a nonblocking warning allows analysis without inventing missing days

#### Scenario: Open session
- **WHEN** a session opens before saving
- **THEN** the app blocks the import without modifying the routine

### Requirement: Exception review
The draft SHALL select all detected days initially, allow individual exclusion and reselection, and require review only for unresolved exceptions. Every field SHALL remain editable.

#### Scenario: Exclude a day
- **WHEN** a day with two exceptions is deselected
- **THEN** its issues leave the pending count and reselecting restores edits without another analysis

### Requirement: Gym interpretation
The importer SHALL resolve MAQ by station number within the linked gym, normalize unique aliases and check variants and compatibility. The first gym SHALL inherit sets and rests from settings and retain printed sets as optional reference.

#### Scenario: Unknown exercise
- **WHEN** a station is known but the exercise is absent from the catalog
- **THEN** the raw name remains editable for review and the user can proceed after resolving it

#### Scenario: Conflicting equipment
- **WHEN** a station is unknown or incompatible or a variant is unclear
- **THEN** the app shows the source for correction without guessing a match

### Requirement: Explicit rounds
The app SHALL recognize clearly marked supersets, bisets and circuits with editable membership and order.

#### Scenario: Unclear boundary
- **WHEN** a mark could include a third exercise
- **THEN** the user reviews the grouping against the source before saving

### Requirement: Historical loads
For the first gym the importer SHALL use only the latest performed weighted set matching gym, exercise, machine and variant. Recovered loads SHALL be editable before saving.

#### Scenario: Changed repetitions
- **WHEN** matching sets used 40, 50 and finally 45 kg and the target changes from 10 to 15 reps
- **THEN** the draft retains 45 kg and requests review with both prescriptions

#### Scenario: Same repetitions
- **WHEN** the exact match has unchanged repetitions
- **THEN** the last weight is applied without confirmation

#### Scenario: No match
- **WHEN** no matching weighted set exists
- **THEN** the load remains undefined without blocking save and ambiguous matches require review

### Requirement: Import destinations
Users SHALL be able to create a routine, append selected days or replace a selected day after explicit confirmation while preserving history.

#### Scenario: Append
- **WHEN** the user adds two days
- **THEN** both follow existing days in selected order

#### Scenario: Completed day
- **WHEN** a completed day is replaced
- **THEN** it remains completed and the replacement is playable next cycle unless explicitly reactivated immediately

#### Scenario: Pending day
- **WHEN** a pending day is replaced
- **THEN** the new exercises are immediately available

### Requirement: Source photos
The app SHALL retain originals locally with the routine for offline viewing, zoom and individual deletion. Backups SHALL include photos by default with an exclusion option.

#### Scenario: Exclude photos
- **WHEN** a backup omits images
- **THEN** local originals remain and the backup restores usable routines without images

#### Scenario: Delete one side
- **WHEN** the user deletes one image
- **THEN** the other side, routine and history remain intact

#### Scenario: Default restore
- **WHEN** a default backup is restored
- **THEN** the original photos are accessible from their routines

### Requirement: Safe outgoing copies
The app SHALL check legibility and prepare metadata-free copies with personal identifiers, dates and private observations removed before external analysis. It SHALL preserve originals locally and allow inspection and correction before sending.

#### Scenario: Private note beside a prescription
- **WHEN** the app cannot reliably separate a private note from an exercise instruction
- **THEN** upload waits for user adjustment and the original remains unchanged

### Requirement: Actionable exception review
TrainingKit SHALL classify each issue as resolved, suggestion or blocking pending decision. The app SHALL show source evidence, group compatible decisions, support individual overrides and block saving selected sessions until all required decisions are resolved. Unambiguous normalization SHALL preserve raw evidence. Suggestions SHALL NOT silently apply changes requiring confirmation.

#### Scenario: Equivalent notation
- **WHEN** a duration says one minute or an unambiguous per-side qualifier appears only in detail
- **THEN** the draft records 60 seconds or the per-side flag respectively without an extra decision

#### Scenario: Conflicting duration
- **WHEN** the repetitions column says 25 seconds and the detail says 20 seconds before two ten-repetition segments
- **THEN** the app shows both readings and requires a duration choice or edit while retaining both later segments

#### Scenario: Shared abdominal suggestion
- **WHEN** several uncolored abdominal exercises share the first-session convention
- **THEN** one confirmation can assign them together or the user can decide individually without changing explicitly colored exercises

#### Scenario: Unresolved structure
- **WHEN** a color cannot be matched, a selected exercise may be missing, a required target is unreadable or an unexplained order collision remains outside explicit rounds
- **THEN** the user must resolve the affected structure before saving and may inspect the source side if the crop is unreliable

#### Scenario: Optional information
- **WHEN** a free-weight exercise has no machine or a load is unavailable without conflicting evidence
- **THEN** the missing optional data alone does not block saving or require confirmation
