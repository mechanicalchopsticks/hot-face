import XCTest

@MainActor
final class WorkoutListUITests: WorkoutUITestCase {
    func testCancelAndConfirmDiscardFromTrainAndActiveWorkout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app)
        activateDayAndOpenTrain(in: app)
        for fromTrain in [false, true] {
            press("Day 1")
            press("Continue workout")
            if !fromTrain { allowWorkoutAccessIfRequested(app) }
            XCTAssertTrue(app.staticTexts["Set 1 of 4"].waitForExistence(timeout: 5))
            press("Complete set")
            XCTAssertTrue(app.staticTexts["Set 1 completed"].waitForExistence(timeout: 8), app.debugDescription)
            if fromTrain {
                press("Close")
                openWorkoutListMenu(in: app)
            } else {
                tap(app.navigationBars["Day 1"].buttons["More"])
            }
            press("Discard workout")
            XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 6), app.debugDescription)
            tap(app.alerts.buttons["Cancel"])
            if fromTrain {
                XCTAssertTrue(button("Continue workout", in: app).exists)
                openWorkoutListMenu(in: app)
            } else {
                XCTAssertTrue(app.staticTexts["Set 1 completed"].exists)
                tap(app.navigationBars["Day 1"].buttons["More"])
            }
            press("Discard workout")
            tap(app.alerts.buttons["Discard workout"])
            XCTAssertTrue(button("Day 1", in: app).waitForExistence(timeout: 8))
            XCTAssertFalse(button("Continue workout", in: app).exists)
        }
    }

    func testOpenWorkoutListActionsAndCompletedFilter() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, rowGroup: "Upper")
        press("Add exercise")
        enter("Curl", in: app.textFields["Exercise name"])
        press("Exercise details")
        press("Exercise group")
        press("Upper")
        tap(app.navigationBars["Exercise details"].buttons["BackButton"])
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        reduceRoutineSets(to: 1, in: app, spanish: false)
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)
        press("Train")
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Complete set")
        press("Close")
        let row = app.staticTexts["Row"]
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["1 of 3 exercises completed"].exists)
        XCTAssertTrue(app.staticTexts["Next"].exists)
        let continueButton = button("Continue workout", in: app)
        for name in ["Row", "Curl", "Press"] {
            XCTAssertLessThan(app.staticTexts[name].frame.maxY, continueButton.frame.minY)
        }
        let filter = app.switches["Hide completed"]
        func toggleFilter() {
            XCTAssertTrue(filter.wait(for: \.isHittable, toEqual: true, timeout: 5))
            filter.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        }
        toggleFilter()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
        toggleFilter()
        XCTAssertTrue(row.waitForExistence(timeout: 5), app.debugDescription)
        press("Edit")
        let curl = app.cells.containing(.staticText, identifier: "Curl").firstMatch
        XCTAssertEqual(app.staticTexts.matching(identifier: "Upper").count, 1)
        let firstRow = app.cells.containing(.staticText, identifier: "Row").firstMatch
        let editingList = XCTAttachment(screenshot: app.screenshot())
        editingList.name = "Grouped list in edit mode"
        add(editingList)
        let handle = curl.buttons["Reorder Curl"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        // Keep the drag on the reorder handle and cross the first row's midpoint.
        let destination = handle.withOffset(CGVector(dx: 0, dy: firstRow.frame.minY + 8 - curl.frame.midY))
        handle.press(forDuration: 0.5, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 0.7)
        press("Done")
        XCTAssertLessThan(app.staticTexts["Curl"].frame.midY, app.staticTexts["Row"].frame.midY)
        swipeWorkoutRow("Curl", in: app)
        for title in ["Select exercise", "Postpone exercise", "Skip exercise"] {
            XCTAssertTrue(button(title, in: app).isHittable)
        }
        let swipe = XCTAttachment(screenshot: app.screenshot())
        swipe.name = "Compact workout list with swipe actions"
        swipe.lifetime = .keepAlways
        add(swipe)
        press("Postpone exercise")
        press("Continue workout")
        XCTAssertTrue(app.staticTexts["Press"].waitForExistence(timeout: 5))
        press("Close")
        swipeWorkoutRow("Press", in: app)
        press("Skip exercise")
        press("Continue workout")
        XCTAssertTrue(app.staticTexts["Curl"].waitForExistence(timeout: 5))
    }

    func testCompletedDayStaysInCycleOrderUntilTheNextCycle() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        func finish(_ day: String) {
            press(day)
            tap(app.navigationBars["Entrenar"].buttons["Más"])
            press("Finalizar entrenamiento")
            press("Finalizar entrenamiento")
            let summary = app.navigationBars["Resumen del entrenamiento"]
            let done = summary.buttons["Listo"]
            XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 8))
            done.tap()
            XCTAssertTrue(summary.waitForNonExistence(timeout: 8))
        }

        createDayWithExercises(in: app, names: ["Sentadilla"], spanish: true)
        tap(app.navigationBars["Editar día"].buttons["BackButton"])
        press("Añadir día")
        press("Añadir ejercicio")
        enter("Remo", in: app.textFields["Nombre del ejercicio"])
        tap(app.navigationBars["Editar ejercicio"].buttons["BackButton"])
        activateDayAndOpenTrain(in: app, spanish: true)
        let first = button("Día 1", in: app)
        let second = button("Día 2", in: app)
        finish("Día 2")
        let completed = app.descendants(matching: .any).matching(identifier: "completedCycleDay").firstMatch
        XCTAssertTrue(completed.waitForExistence(timeout: 8))
        XCTAssertTrue(completed.label.contains("Día 2"))
        XCTAssertFalse(second.exists)
        XCTAssertTrue(first.isEnabled)
        XCTAssertLessThan(first.frame.minY, completed.frame.minY)
        XCTAssertTrue(app.staticTexts["1 de 2 días completados"].exists)
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "Cycle day selection"
        capture.lifetime = .keepAlways
        add(capture)
        finish("Día 1")
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertTrue(first.isEnabled)
        XCTAssertTrue(second.isEnabled)
        XCTAssertTrue(app.staticTexts["0 de 2 días completados"].exists)
    }

    func testDayOpensListAndSkippedExerciseCanBeRestored() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Row", "Press"], sets: 1)
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        let resume = button("Continue workout", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["workoutSetName"].exists)

        swipeWorkoutRow("Row", in: app)
        press("Skip exercise")
        swipeWorkoutRow("Press", in: app)
        press("Skip exercise")
        XCTAssertTrue(resume.wait(for: \.isEnabled, toEqual: false, timeout: 5))
        swipeWorkoutRow("Press", in: app)
        press("Restore exercise")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Complete set")
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        swipeWorkoutRow("Row", in: app)
        press("Restore exercise")
        XCTAssertTrue(resume.wait(for: \.isEnabled, toEqual: true, timeout: 5))
        press("Continue workout")
        XCTAssertEqual(app.staticTexts["workoutSetName"].label, "Row")
    }

    func testPreviewSupersetMemberAndRestoreSkippedExerciseAtLargeTextSize() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Row", "Press", "Curl"], sets: 1)
        press("Supersets")
        selectSupersetMembers(in: app)
        press("Create superset")
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        previewExercise("Press", in: app)
        XCTAssertTrue(app.staticTexts["Sets completed: 0 of 1"].exists)
        press("Close")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        XCTAssertEqual(app.staticTexts["workoutSetName"].label, "Row")
        press("Complete set")
        press("Close")
        previewExercise("Row", in: app)
        XCTAssertTrue(app.staticTexts["Completed"].exists)
        XCTAssertTrue(app.staticTexts["Sets completed: 1 of 1"].exists)
        XCTAssertFalse(button("Skip exercise", in: app).exists)
        press("Close")

        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        if !app.staticTexts["Curl"].isHittable { app.swipeUp() }
        previewExercise("Curl", in: app)
        for title in ["Select exercise", "Postpone exercise", "Skip exercise"] {
            let action = button(title, in: app)
            for _ in 0..<6 where !action.isHittable { app.swipeUp() }
            XCTAssertTrue(action.isHittable)
        }
        press("Skip exercise")
        XCTAssertTrue(app.navigationBars["Exercise details"].waitForNonExistence(timeout: 5))
        previewExercise("Curl", in: app)
        XCTAssertTrue(app.staticTexts["Skipped"].exists)
        let restore = button("Restore exercise", in: app)
        for _ in 0..<6 where !restore.isHittable { app.swipeUp() }
        tap(restore)
        XCTAssertTrue(app.navigationBars["Exercise details"].waitForNonExistence(timeout: 5))
    }

    func testAdjustExerciseTilesSaveTheSelectedCounts() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Row"])
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("More")
        press("Adjust exercise")
        tap(app.buttons.matching(NSPredicate(format: "label == 'Decrease' AND value == 'Sets'")).firstMatch)
        tap(app.buttons.matching(NSPredicate(format: "label == 'Increase' AND value == 'Repetitions'")).firstMatch)
        press("Save")
        XCTAssertTrue(app.staticTexts["Set 1 of 3"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["11"].exists)
    }

    func testAdjustAndSaveTwoDifferentSegments() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Bridge"])
        press("Bridge")
        press("Add segment")
        tap(app.buttons.matching(identifier: "segmentType.seconds").element(boundBy: 1))
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("More")
        press("Adjust exercise")
        tap(app.steppers.firstMatch.buttons.element(boundBy: 1))
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Timed hold")).firstMatch)
        tap(app.buttons["durationSeconds"])
        press("15")
        press("Save")
        XCTAssertTrue(app.staticTexts["11 reps + 0:15"].waitForExistence(timeout: 5), app.debugDescription)
    }

    func testCloseOpensTheWorkoutListForAddingAndReplacingExercises() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app)
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("More")
        XCTAssertTrue(button("Adjust exercise", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(button("Exercises", in: app).exists)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8)).tap()
        let close = app.navigationBars["Day 1"].buttons["Close"]
        XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        close.tap()

        openWorkoutListMenu(in: app)
        press("Add exercise")
        press("Row")
        XCTAssertTrue(app.navigationBars["Train"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "Row").count, 2)
        openWorkoutListMenu(in: app)
        press("Replace exercise")
        press("Press")
        XCTAssertTrue(app.navigationBars["Train"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "Press").count, 2)
        press("Continue workout")
        XCTAssertEqual(app.staticTexts["workoutSetName"].label, "Press")
    }

    func testInlineFeedbackKeepsCompletedExerciseWhenPreviewChanges() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Row", "Press", "Curl"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        reduceRoutineSets(to: 1, in: app, spanish: false)
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)
        press("Train")
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Complete set")
        let question = app.staticTexts["How did Row feel?"]
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        for choice in ["Hard", "OK", "Easy"] { XCTAssertTrue(button(choice, in: app).exists) }
        press("Close")
        swipeWorkoutRow("Curl", in: app)
        press("Select exercise")
        press("Continue workout")
        XCTAssertEqual(app.staticTexts["workoutSetName"].label, "Curl")
        XCTAssertTrue(question.exists)
        press("Hard")
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        XCTAssertTrue(button("End rest", in: app).exists)
        let countdown = app.staticTexts["Rest remaining"]
        guard let previous = countdown.value as? String else { return XCTFail("Missing countdown") }
        let tick = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", previous), object: countdown)
        XCTAssertEqual(XCTWaiter.wait(for: [tick], timeout: 5), .completed)
    }

    func testPostponeCyclesInPlaceAndStartsTheDisplayedExercise() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Remo", "Sentadilla", "Press"], sets: 1, spanish: true)
        openWorkoutInSpanish(app)
        let next = app.staticTexts["workoutSetName"]
        let question = app.staticTexts["¿Cómo sentiste Remo?"]
        press("Completar serie")
        XCTAssertTrue(question.waitForExistence(timeout: 5))
        XCTAssertEqual(next.label, "Sentadilla")
        let hard = button("Difícil", in: app).frame
        let ok = button("OK", in: app).frame
        let easy = button("Fácil", in: app).frame
        XCTAssertEqual(hard.width, ok.width, accuracy: 1)
        XCTAssertEqual(easy.width, ok.width, accuracy: 1)
        XCTAssertEqual(ok.midX, app.frame.midX, accuracy: 1)
        XCTAssertLessThan(question.frame.maxY, ok.minY)
        XCTAssertLessThan(ok.maxY, next.frame.minY)
        let restScreen = XCTAttachment(screenshot: app.screenshot())
        restScreen.name = "Rest with exercise feedback"
        restScreen.lifetime = .keepAlways
        add(restScreen)
        for candidate in ["Press", "Sentadilla", "Press"] {
            press("Posponer")
            XCTAssertEqual(next.label, candidate)
            XCTAssertTrue(question.exists)
        }
        for choice in ["Difícil", "OK", "Fácil"] { XCTAssertTrue(button(choice, in: app).exists) }
        press("OK")
        XCTAssertTrue(question.waitForNonExistence(timeout: 5))
        press("Terminar descanso")
        XCTAssertEqual(next.label, "Press")
        press("Completar serie")
        XCTAssertTrue(app.staticTexts["¿Cómo sentiste Press?"].waitForExistence(timeout: 5))
        XCTAssertEqual(next.label, "Sentadilla")
        XCTAssertFalse(button("Posponer", in: app).exists)
        press("Fácil")
        press("Terminar descanso")
        press("Completar serie")
    }
}
