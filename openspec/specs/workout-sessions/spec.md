# workout-sessions Specification

## Purpose

Guide workouts offline and save progress while distinguishing the usual prescription from what the user actually performed.

## Requirements

### Requirement: Fully offline workouts
The app SHALL support starting, logging, adjusting, recovering and finishing workouts offline. The screen SHALL show the current exercise, its station when available, equipment, instructions and current set prescription.

#### Scenario: Train offline
- **WHEN** the user trains offline
- **THEN** all progress is saved locally and a pending backup does not block the session

### Requirement: Quick set logging
One tap on Complete Set SHALL record the displayed values and start the applicable rest. The user SHALL be able to correct the set during rest. A per-side set SHALL include both sides.

#### Scenario: Per-side repetitions
- **WHEN** the user finishes 10 repetitions on each side and taps Complete Set
- **THEN** the app records one set of 10 repetitions per side and starts the rest

### Requirement: Optional repetition count for sets performed to failure
For a set prescribed to failure, one tap on Complete Set SHALL mark the set complete and start the applicable rest without requiring a repetition count. During rest, the user SHALL be able to enter the actual repetitions for that set. The workout history SHALL retain each completed set, with its count left unspecified when the user omits it.

#### Scenario: Record repetitions for only one of two completed sets
- **WHEN** the user completes two sets prescribed to failure, enters 12 repetitions during the first rest and leaves the second count blank
- **THEN** the history shows both sets as complete, with 12 repetitions for the first and no recorded count for the second
- **AND** the exercise remains prescribed to failure

### Requirement: Session adjustments
The app SHALL allow the user to change the weight, set count, repetitions, duration or exercise, reuse previous temporary adjustments and add exercises from any group. Adjustments SHALL apply only to the session unless the user explicitly saves them as usual settings.

#### Scenario: Add an exercise
- **WHEN** the user adds an exercise during a workout without saving it as usual
- **THEN** the exercise appears in the session and its history and is absent from the next cycle

#### Scenario: Save a replacement
- **WHEN** the user saves a replacement as usual
- **THEN** the app records the permanent change and resets the exercise’s effort balance

### Requirement: Exercise order and skips
The app SHALL allow the user to postpone an exercise, select another pending exercise, return to the postponed exercise and skip exercises. Changes to session order SHALL preserve the usual order.

#### Scenario: Restore an omitted exercise
- **WHEN** the user restores a skipped exercise from its row during an open workout
- **THEN** its completed sets are retained and its remaining sets become pending
- **AND** restoring it during another timed set leaves that set and its timer running
- **AND** if only skipped exercises remain, the session stays open on the list until the user restores an exercise or explicitly finishes

#### Scenario: An occupied station
- **WHEN** the user postpones an exercise, performs another and returns to the first
- **THEN** the app retains progress for both exercises without recording a routine change

### Requirement: Exercise groups in the Train list
Train lists for selecting, postponing or reordering exercises SHALL use the day editor’s group headings: one heading per visible group when at least two are present, counting unassigned exercises as one localized “Ungrouped” section. The list SHALL preserve session order within each group and SHALL leave the next exercise determined by the session sequence.

#### Scenario: Show groups while keeping the next exercise in session order
- **WHEN** the Spanish Train list opens with a squat, a walk and a lunge in session order, with the squat and lunge assigned to “Pierna” and the walk unassigned
- **THEN** the list shows the squat and lunge under “Pierna” and the walk under “Sin grupo”
- **AND** completing the squat leaves the walk next in the session

#### Scenario: Only one group is visible
- **WHEN** the visible exercise list contains only members of one named group or only unassigned exercises
- **THEN** Train shows those exercises in session order without a group heading

#### Scenario: Superset spans categories
- **WHEN** row and press form a superset in a session ordered row, squat, press
- **THEN** the list places a single labeled row/press block at the row position under the category of row, with each member displayed once
- **AND** dragging the block moves both members together in their relative order for this session

### Requirement: Partial completion preserves performed work
The app SHALL permanently close a session when the user finishes it, retain performed sets and ratings, mark the remaining work as unperformed and mark the cycle day complete. It SHALL retain incomplete workouts.

#### Scenario: Finish before completing all work
- **WHEN** the user finishes after two sets of a four-set exercise
- **THEN** the app retains both sets, allows a rating for the partial exercise and leaves no pending work for another session

#### Scenario: Last exercise
- **WHEN** the user finishes the last set of the last pending exercise and all other exercises are complete
- **THEN** the app shows the finished workout immediately without starting a final rest

### Requirement: Open session recovery
The app SHALL retain progress after an unexpected closure and allow the user to continue or finish the work already performed, even on another date. Locking the phone or leaving the app SHALL keep the session open.

#### Scenario: Recover the next day
- **WHEN** the user opens the app the next day with a pending session
- **THEN** the app offers to continue the session or finish the work already saved, and only finishing marks the cycle day complete

### Requirement: An active HealthKit session during training
With workout permission, HotFace SHALL start a HealthKit workout session when the user starts or continues training. It SHALL keep that session active across sets, pauses, rests, exercise changes and normal iPhone locking. Closing the workout screen or finishing the workout SHALL end the HealthKit session and discard its Health data. When Health is unavailable or permission is denied, the local workout SHALL remain usable.

#### Scenario: Continue through rest without reopening HotFace
- **WHEN** a timed set and its rest expire while the iPhone is locked with Live Activities enabled
- **THEN** the card shows the next set ready for the user and the same HealthKit session continues into that set

#### Scenario: Leave a workout for later
- **WHEN** the user closes a workout and later chooses **Continue workout**
- **THEN** HealthKit ends when the user leaves and starts again when they continue, and HotFace retains the saved progress

### Requirement: Show the latest workout cue
HotFace SHALL keep the most recently delivered workout cue visible and remove older delivered workout cues when it can run, including when it resumes after suspension.

#### Scenario: Complete work manually
- **WHEN** the user logs a set, finishes a hold early or ends rest from an available app or Lock Screen control
- **THEN** the command updates the session silently and cancels outstanding alerts for that phase

#### Scenario: A rest cue follows a hold cue
- **WHEN** iOS delivers the hold and end-of-rest notifications in sequence while the iPhone is locked and workout sounds are enabled
- **THEN** HotFace keeps the end-of-rest notification and removes the earlier hold notification
- **AND** the user hears both cues
- **AND** future cue sounds remain scheduled and unrelated notifications are preserved

### Requirement: Supersets
The app SHALL support usual and temporary supersets, including exercises from different groups, with equal prescribed set counts and different repetitions or durations. Starting when the superset is formed, each round SHALL include the next pending set of each member that still has work, in day order. The app SHALL rest between rounds, including when only one member remains. The user SHALL be able to dissolve a superset during a workout and explicitly save a change as usual.

#### Scenario: Group exercises with incompatible set counts
- **WHEN** the user groups exercises with different set counts
- **THEN** the app requires a common set count before activating the superset

#### Scenario: Form a superset after starting an exercise
- **WHEN** the user groups row and press in that order for three sets each after completing row sets 1 and 2
- **THEN** round 1 contains row set 3 followed immediately by press set 1, round 2 contains press set 2, and round 3 contains press set 3
- **AND** the app starts the configured between-round rest after press set 1 and again after press set 2
- **AND** if the user reopens the workout immediately after logging row set 3, the app shows press set 1 in round 1 of 3, ready to start

#### Scenario: Dissolve a superset during a session
- **WHEN** the user dissolves the superset
- **THEN** the app retains performed sets and makes each member’s remaining sets available without duplication

### Requirement: Cardio
The app SHALL represent cardio through instructions and a duration timer. The initial scope SHALL exclude recording distance, speed and resistance.

#### Scenario: Prescribed cardio
- **WHEN** the user starts a 15-minute cardio exercise
- **THEN** the app shows its instructions and a duration timer

### Requirement: Open workout list and actions
Train SHALL provide the single exercise list for an open workout, show exercise progress and identify the next set. Continue Workout SHALL remain visible while scrolling. The toolbar menu SHALL offer workout management actions, including Finish Workout. Users SHALL be able to hide and restore checked completed entries, swipe for applicable exercise actions, and drag to reorder in edit mode.

#### Scenario: Start a training day
- **WHEN** the user starts an available day in Train
- **THEN** the app creates the session and displays its exercise list so the user can review or change what comes next
- **AND** Continue Workout opens the current set screen when an exercise is pending

#### Scenario: Manage exercises from the set screen
- **WHEN** the user closes the set screen
- **THEN** Train shows the open workout’s exercise list
- **AND** when no set timer is active, the list offers adding an exercise, replacing the next exercise and managing applicable supersets

#### Scenario: Review or change the next exercise
- **WHEN** the user views the open workout list
- **THEN** each row shows the exercise prescription and any assigned load, and the next exercise shows its set number
- **AND** swiping a pending row while no set timer is active reveals icon buttons with accessible names for selecting, postponing and skipping the exercise

#### Scenario: Identify supersets in the exercise list
- **WHEN** a superset occupies part of a group in the workout list or its edit mode
- **THEN** a labeled bracket spans its first through last visible member, including when only one member is visible
- **AND** each visible member is identified as a superset exercise for VoiceOver
- **AND** the bracket ends before the next independent exercise or superset, with both ends visible inside the rounded section at standard and accessibility text sizes

#### Scenario: Identify a whole-group superset
- **WHEN** one superset occupies the entire group
- **THEN** the section heading identifies the group as a superset

#### Scenario: Preview a workout exercise
- **WHEN** the user holds an exercise row in the workout list outside edit mode or invokes its accessible details action
- **THEN** an expandable, scrollable half-height sheet shows that exercise’s name, set progress and prescription with the same details as the next-exercise card, including when another exercise or superset member is next
- **AND** opening and dismissing the sheet preserves workout progress and selection
- **AND** dragging in edit mode continues to reorder exercises

#### Scenario: Act from an exercise preview
- **WHEN** an exercise has swipe actions
- **THEN** its preview offers the same commands as labeled buttons, including restore for a skipped exercise
- **AND** invoking a command closes the sheet and updates the workout list

#### Scenario: Inspect an exercise without actions
- **WHEN** the user previews a completed exercise or a pending exercise during a set timer
- **THEN** its information remains available without action buttons
- **AND** completed and skipped exercises show their respective statuses

#### Scenario: Return to an open workout
- **WHEN** the user hides completed exercises and then restores them
- **THEN** completed entries reappear checked and the session retains its progress and order

### Requirement: Superset round overview
During a superset the app SHALL identify the round, show every member in order and distinguish completed, current and upcoming exercises.

#### Scenario: Rest between rounds
- **WHEN** a round ends and the next round has yet to begin
- **THEN** the overview remains visible and identifies the next round's starting exercise

### Requirement: Discard an open workout
The app SHALL offer a confirmed discard from Train and during training. Discard SHALL remove the workout and its performed sets from recovery and history, end its timers and activities, and leave the day available to restart. Ratings, their effects on progression, and changes explicitly saved as usual SHALL persist.

#### Scenario: Cancel discard
- **WHEN** the user cancels the confirmation
- **THEN** the workout can continue with its existing progress

#### Scenario: Restart after discard
- **WHEN** the user confirms discard after logging a set and saving a prescription as usual
- **THEN** restarting the day uses the saved prescription with no completed sets from the discarded session

#### Scenario: Keep ratings after discard
- **WHEN** the user discards a workout with a rated exercise
- **THEN** the rating and its contribution to progression remain, including for workouts opened before this update

### Requirement: Contextual Up Next card
The active workout SHALL identify whether the upcoming work is another set of the same exercise, a different exercise, or the next member of a superset. It SHALL name the exercise and show the applicable set or round.

#### Scenario: Rest within an exercise
- **WHEN** the first of three press sets ends and the second press set follows
- **THEN** the card identifies the next set as press, set 2 of 3, and offers no exercise postponement

#### Scenario: Change exercises
- **WHEN** press ends and squat follows after rest
- **THEN** the card identifies squat as the next exercise and shows its upcoming set

#### Scenario: Transition within a superset
- **WHEN** row follows press in round 2 of a three-round superset
- **THEN** the card identifies row as the next superset member and shows round 2 of 3 without inserting a rest between members

### Requirement: Circular postponement during inter-exercise rest
During an inter-exercise rest the user SHALL be able to tap Postpone on the card to select the next pending block in session order and wrap to the first. The selected block SHALL be performed next, with remaining blocks retaining their relative order. Browsing SHALL keep the workout view open and the rest deadline intact.

#### Scenario: Choose after several passes
- **WHEN** the pending order is A, B, C, D and the user repeatedly postpones
- **THEN** the card previews B, C, D, A and repeats in that order on further taps
- **AND** performing C leaves A, B, D in order, while performing B after postponing only A leaves A, C, D

#### Scenario: Postpone a superset
- **WHEN** the next block contains B and C in a superset and the user postpones it
- **THEN** the next eligible block appears and both members remain together in their original order
- **AND** after the user explicitly dissolves the superset, its pending exercises can be postponed individually

#### Scenario: One remaining block
- **WHEN** only one eligible block remains
- **THEN** the card displays it with no actionable Postpone control
