# workout-timers Specification

## Purpose

Guide exercise and rest periods with distinct cues and keep timing when the user locks the iPhone or switches apps.

## Requirements

### Requirement: Exercise timer
The app SHALL visually distinguish exercise from rest and allow the user to start, pause, resume and end a timed set early. Starting or resuming SHALL include three seconds of preparation. The app SHALL support configurable pauses between holds and configurable automatic restart.

#### Scenario: Resume a set
- **WHEN** the user resumes a paused exercise
- **THEN** the app gives the three-second preparation cue and continues the timer from the remaining time

#### Scenario: End a set early
- **WHEN** the user ends a timed set early
- **THEN** the app records the duration performed and proceeds to the corresponding rest or transition

### Requirement: Configurable rests
The app SHALL time rests, initially using 1:45 between sets and 2:15 between exercises. The user SHALL be able to configure rests for a routine, an exercise or a superset. The app SHALL allow the user to apply −15 s, apply +15 s or end the current rest. These actions SHALL affect only that rest.

#### Scenario: Heavy exercise
- **WHEN** the user sets rests of 2:15 between sets and 3:00 between exercises for one exercise
- **THEN** its rests use those durations and the general settings stay the same

#### Scenario: Immediate adjustment
- **WHEN** the user taps +15 s during a rest
- **THEN** the app adds 15 seconds to the remaining time and preserves the duration of future rests

### Requirement: End of rest
When a rest expires or the user ends it, the app SHALL stop the rest timer and leave the next set or exercise ready for the user to start. When a rest expires, the app SHALL play an audible cue.

#### Scenario: Return after a rest
- **WHEN** the rest expires while the user is outside the app and the user returns
- **THEN** the next set or exercise is waiting to start, without restarting the rest or automatically starting the exercise

### Requirement: Timer continuity and Lock Screen actions
Timers SHALL continue when the iPhone is locked or the user switches apps. From the Lock Screen, the user SHALL be able to complete a set and start its rest, and to start, pause and resume timed exercises.

#### Scenario: Timed set with the iPhone locked
- **WHEN** a regular timed set ends with the iPhone locked
- **THEN** the cue sounds and the corresponding rest begins without requiring the user to open the app

### Requirement: Distinct audio cues
Preparation, hold expiry and rest expiry SHALL each use three distinctively voiced beats starting two seconds before expiry, one second before expiry and at expiry. The final tone SHALL last longer. Playback SHALL use the same tones in Train and on the Lock Screen. Background music SHALL remain attenuated between beats and return to its previous level after the final tone.

#### Scenario: Prepare or resume
- **WHEN** a timed exercise enters preparation
- **THEN** Train shows the large hold-style countdown and progress bar over a yellow-to-amber gradient
- **AND** two matching pulses and a higher final tone announce the start without a visible notification

#### Scenario: Reach a natural deadline
- **WHEN** a hold expires, even at the end of a side or set
- **THEN** the ascending achievement sequence resolves with one visible notification at zero
- **WHEN** rest expires
- **THEN** the descending, gentle rest sequence resolves with one visible notification at zero

#### Scenario: Count down while the iPhone is locked
- **WHEN** the user locks the iPhone during an active Health workout or starts preparation from its Live Activity
- **THEN** preparation, hold and rest play their scheduled beats through the active audio route
- **AND** only natural hold and rest expiry deliver a visible notification and each final tone sounds once

#### Scenario: Change a running timer
- **WHEN** the user pauses, cancels, resumes, changes the rest deadline or ends a phase early
- **THEN** only future beats of the applicable phases remain scheduled, with no catch-up tones for missed beats

### Requirement: Transitions between sides and superset exercises
For timed exercises performed per side, the app SHALL time each side separately and wait for the user to start the second side after the cue for the first. In supersets, the app SHALL wait for the user to start the next exercise in the round and rest only at the end of the round.

#### Scenario: First side
- **WHEN** the timer for the first side ends
- **THEN** the app plays a cue and waits for the second side to start without starting a rest between sets

#### Scenario: Intermediate exercise in a superset
- **WHEN** a timed exercise ends and another exercise remains in the round
- **THEN** the app plays a cue and leaves the next exercise ready for the user to start without starting a round rest

### Requirement: Configure and display durations in minutes and seconds
Duration editors, including in-session adjustments, SHALL provide minute and second selectors with maximum totals of 10:00 for rests and 60:00 for other durations. Duration displays throughout the app and Live Activity SHALL use minutes and two-digit seconds.

#### Scenario: Select a maximum
- **WHEN** the user selects ten minutes for a rest or sixty minutes for another duration
- **THEN** zero is the only selectable seconds value at that maximum

#### Scenario: Observe a running countdown
- **WHEN** a timer has 75 seconds remaining
- **THEN** the app and Live Activity display 1:15
