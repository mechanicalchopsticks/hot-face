import XCTest

@MainActor
final class RoutineEditorUITests: XCTestCase {
    func testSuggestedNamesInEnglish() { verifySuggestedNames(spanish: false) }
    func testSuggestedNamesInSpanish() { verifySuggestedNames(spanish: true) }
    func testCustomSetCountInEnglish() { verifyCustomSetCount(spanish: false) }
    func testCustomSetCountInSpanish() { verifyCustomSetCount(spanish: true) }

    func testGymProfileReflectsEditedInventoryAndEquipment() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        launch(app, spanish: true)
        func press(_ label: String) { tap(button(label, in: app)) }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        press("Ajustes")
        for name in ["Gimnasio Norte", "Gimnasio Centro"] {
            press("Añadir gimnasio")
            enter(name, in: app.textFields["Nombre del gimnasio"])
            press("Guardar")
        }
        XCTAssertEqual(button("Gimnasio Norte", in: app).value as? String, "Gimnasio activo")
        capture("Gym settings")
        press("Gimnasio Norte")
        press("Discos")
        let fields = app.textFields.matching(identifier: "Peso")
        let originalCount = fields.count
        press("Añadir peso")
        let added = fields.element(boundBy: originalCount)
        tap(added)
        added.typeText("20")
        let unit = app.segmentedControls.element(boundBy: originalCount)
        tap(unit.buttons["kg"])
        press("Guardar")
        let plates = button("Discos", in: app)
        XCTAssertTrue(plates.label.contains("20 kg"), plates.label)
        XCTAssertTrue(plates.label.contains("45 lb"), plates.label)
        press("Discos")
        XCTAssertEqual(fields.count, originalCount + 1)
        capture("Gym inventory")
        press("Cancelar")
        press("Añadir equipo")
        enter("Prensa de piernas", in: app.textFields["Nombre del equipo"])
        enter("B4", in: app.textFields["Estación (opcional)"])
        press("Tipo de equipo")
        press("Máquina de discos")
        let base = app.textFields["Peso base (opcional)"]
        let limit = app.textFields["Máximo añadido por lado (opcional)"]
        tap(base)
        base.typeText("35")
        tap(limit)
        limit.typeText("80")
        press("Guardar")
        let equipment = button("Prensa de piernas", in: app)
        XCTAssertTrue(equipment.label.contains("B4"), equipment.label)
        capture("Gym profile")
        tap(equipment)
        XCTAssertEqual(base.value as? String, "35")
        XCTAssertEqual(limit.value as? String, "80")
        capture("Gym equipment")
    }

    func testGymNameKeepsDraftSpacesUntilSave() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        launch(app, spanish: false)
        tap(button("Settings", in: app))
        tap(button("Add gym", in: app))
        let field = app.textFields["Gym name"]
        tap(field)
        field.typeText(" ")
        XCTAssertFalse(button("Save", in: app).isEnabled)
        field.typeText("North ")
        XCTAssertEqual(field.value as? String, " North ")
        field.typeText("Gym ")
        tap(button("Save", in: app))
        XCTAssertTrue(button("North Gym", in: app).waitForExistence(timeout: 5))
    }

    func testWeightProgressionPreferenceSurvivesCancellingExerciseEdits() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        let picker = app.buttons["weightProgressionMode"]
        launch(app, spanish: false)
        press("Settings")
        XCTAssertTrue(app.staticTexts["No gym configured"].waitForExistence(timeout: 5))
        tap(picker)
        press("Aggressive")
        press("Add gym")
        enter("Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Routines")
        press("Add routine")
        press("Add day")
        press("Add exercise")
        openSetSettings(in: app, spanish: false)
        XCTAssertTrue(
            picker.label.contains("Aggressive") || picker.value as? String == "Aggressive", picker.debugDescription)
        tap(picker)
        press("Conservative")
        tap(app.navigationBars["Sets and rest"].buttons["BackButton"])
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        press("Cancel")
        press("Settings")
        XCTAssertTrue(
            picker.label.contains("Conservative") || picker.value as? String == "Conservative", picker.debugDescription)
    }

    func testReviewRecordedLoadAfterSelectingFromLongInventory() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let name = "Press de hombros"
        func press(_ title: String) { tap(button(title, in: app)) }
        func back(_ title: String) { tap(app.navigationBars[title].buttons["BackButton"]) }
        func addPress() {
            press("Añadir ejercicio")
            enter(name, in: app.textFields["Nombre del ejercicio"])
            let equipment = button("Equipos", in: app)
            if !equipment.isHittable { app.swipeUp() }
            tap(equipment)
            press("Máquina selectora")
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        createDayWithExercises(in: app, names: [], sets: 1, spanish: true)
        addPress()
        press("Carga habitual")
        let last = button("150 kg", in: app)
        for _ in 0..<6 where !last.isHittable { app.swipeUp() }
        tap(last)
        XCTAssertTrue(last.isSelected)
        let chosen = button("15 kg", in: app)
        app.swipeDown()
        app.swipeDown()
        tap(chosen)
        XCTAssertTrue(chosen.wait(for: \.isSelected, toEqual: true, timeout: 5), app.debugDescription)
        app.swipeDown()
        capture("Usual load grid")
        back("Carga habitual")
        back("Editar ejercicio")
        openWorkoutInSpanish(app)
        press("Completar serie")
        press("Listo")
        press("Rutinas")
        press("Añadir rutina")
        press("Añadir día")
        addPress()
        press("Revisar carga anterior")
        XCTAssertTrue(app.staticTexts["15 kg"].exists)
        press("Dejar sin definir")
        press("Revisar carga anterior")
        let field = app.textFields["Peso nuevo"]
        tap(field)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
        XCTAssertFalse(button("Confirmar carga", in: app).isEnabled)
        field.typeText("20")
        capture("Previous load comparison")
        press("Confirmar carga")
        let usual = button("Carga habitual", in: app)
        XCTAssertTrue(usual.waitForExistence(timeout: 5))
        XCTAssertTrue(usual.label.contains("20 kg"), usual.label)
        XCTAssertFalse(button("Revisar carga anterior", in: app).exists)
    }

    func testWeightProgressionOffersAfterRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        func completeSet() {
            let complete = button("Complete set", in: app)
            XCTAssertTrue(complete.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
            complete.tap()
        }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<5 where !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, app.debugDescription)
        }
        launch(app, spanish: false)
        press("Settings")
        let mode = app.buttons["weightProgressionMode"]
        tap(mode)
        press("Conservative")
        press("Add gym")
        enter("Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Gym")
        press("Add equipment")
        enter("Stack", in: app.textFields["Equipment name"])
        press("Equipment type")
        press("Selectorized machine")
        press("Weight unit")
        press("lb")
        for (index, amount) in ["50", "57.5"].enumerated() {
            press("Add load")
            let field = app.textFields.matching(identifier: "Weight").element(boundBy: index)
            tap(field)
            field.typeText(amount)
        }
        press("Save")
        tap(app.navigationBars["Gym"].buttons["BackButton"])
        press("Routines")
        press("Add routine")
        reduceRoutineSets(to: 1, in: app, spanish: false)
        press("Add day")
        for name in ["Row", "Press"] {
            press("Add exercise")
            enter(name, in: app.textFields["Exercise name"])
            reveal(app.steppers["Reps: 10"])
            reveal(button("Equipment", in: app))
            press("Equipment")
            press("Stack")
            reveal(button("Usual load", in: app))
            press("Usual load")
            press("50 lb")
            tap(app.navigationBars["Usual load"].buttons["BackButton"])
            tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        }
        activateDayAndOpenTrain(in: app)
        for session in 1...2 {
            press("Day 1")
            press("Continue workout")
            if session == 1 { allowWorkoutAccessIfRequested(app) }
            completeSet()
            press("End rest")
            completeSet()
            for _ in 0..<2 {
                let easy = app.buttons["Easy"].firstMatch
                reveal(easy)
                tap(easy)
            }
            press("Done")
        }
        press("Day 1")
        press("Continue workout")
        func checkOffer(load: String, reps: Int) {
            let field = button("Load", in: app)
            reveal(field)
            XCTAssertTrue(field.label.contains(load) || field.value as? String == load, field.debugDescription)
            XCTAssertTrue(app.steppers["\(reps) reps"].exists)
        }
        checkOffer(load: "50 lb", reps: 12)
        completeSet()
        press("End rest")
        press("Close")
        press("Settings")
        tap(mode)
        press("Aggressive")
        app.terminate()
        launch(app, spanish: false)
        press("Settings")
        XCTAssertTrue(mode.label.contains("Aggressive") || mode.value as? String == "Aggressive", mode.debugDescription)
        press("Train")
        press("Continue workout")
        XCTAssertTrue(app.staticTexts["Press"].waitForExistence(timeout: 5))
        checkOffer(load: "57.5 lb", reps: 10)
    }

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

    private func previewExercise(_ name: String, in app: XCUIApplication) {
        app.staticTexts[name].firstMatch.press(forDuration: 0.8)
        XCTAssertTrue(app.navigationBars["Exercise details"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["exercisePeekName"].label, name)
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

    func testPrescriptionHistoryHighlightsWeightAndRepetitionsInSpanish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_ROUTINE_DATE"] = "2026-11-15T12:00:00Z"
        func press(_ title: String) { tap(button(title, in: app)) }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<5 where !element.isHittable { app.swipeUp() }
            tap(element)
        }
        func setWeight(_ value: String) {
            reveal(button("Carga habitual", in: app))
            press(value)
            tap(app.navigationBars["Carga habitual"].buttons["BackButton"])
        }
        func openSavedExercise() {
            press("Noviembre de 2026")
            press("Día 1")
            press("Remo sentado")
        }
        func saveEdit() {
            tap(app.navigationBars["Editar ejercicio"].buttons["BackButton"])
            tap(app.navigationBars["Editar día"].buttons["BackButton"])
            if !button("Guardar", in: app).exists { tap(app.navigationBars.buttons["Más"]) }
            press("Guardar")
        }
        createDayWithExercises(in: app, names: ["Remo sentado"], sets: 3, spanish: true)
        press("Remo sentado")
        reveal(button("Equipos", in: app))
        press("Máquina selectora")
        setWeight("10 kg")
        tap(app.navigationBars["Editar ejercicio"].buttons["BackButton"])
        activateDayAndOpenTrain(in: app, spanish: true)
        press("Rutinas")
        openSavedExercise()
        reveal(app.steppers["Repeticiones: 10"].buttons.element(boundBy: 1))
        saveEdit()
        openSavedExercise()
        setWeight("15 kg")
        saveEdit()
        press("Historial")
        press("Cambios de prescripción habitual")
        let rows = app.descendants(matching: .any).matching(identifier: "prescriptionDifference")
        XCTAssertTrue(
            rows.matching(
                NSPredicate(
                    format: "label CONTAINS %@ AND label CONTAINS %@ AND label CONTAINS %@", "Peso", "10 kg", "15 kg")
            ).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(
            rows.matching(
                NSPredicate(
                    format: "label CONTAINS %@ AND label CONTAINS %@ AND label CONTAINS %@", "Repeticiones", "10", "11")
            ).firstMatch.exists)
        XCTAssertTrue(app.staticTexts["3 series · 11 repeticiones"].exists)
        XCTAssertTrue(app.staticTexts["3 series · 10 kg"].exists)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Prescription changes in Spanish"
        attachment.lifetime = .keepAlways
        add(attachment)
        press("Detalles de la prescripción")
        XCTAssertTrue(app.staticTexts["Prescripción anterior"].exists)
        XCTAssertTrue(app.staticTexts["Prescripción nueva"].exists)
    }

    func testNoteCardsShowGeneralAndSessionContext() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        func addNote(_ text: String) {
            press("Añadir nota")
            let field = app.textViews["Texto de la nota"]
            tap(field)
            field.typeText(text)
            press("Guardar")
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let general = "Guardar una banda corta en el bolso."
        let specific = "Dejar los seguros en la posición 4."
        createDayWithExercises(in: app, names: ["Sentadilla"], sets: 1, spanish: true)
        openWorkoutInSpanish(app)
        press("Completar serie")
        let summary = app.navigationBars["Resumen del entrenamiento"]
        let done = summary.buttons["Listo"]
        XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 8))
        done.tap()
        XCTAssertTrue(summary.waitForNonExistence(timeout: 8))

        tap(app.tabBars.buttons["Historial"])
        press("Notas")
        addNote(general)
        let cards = app.buttons.matching(identifier: "historyNoteCard")
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(cards.firstMatch.label.contains("General"))
        tap(app.navigationBars["Notas"].buttons["BackButton"])

        tap(app.buttons["historySession"].firstMatch)
        press("Notas de la sesión")
        XCTAssertTrue(app.staticTexts["Día 1 · Gym"].waitForExistence(timeout: 5))
        XCTAssertEqual(cards.count, 0)
        addNote(specific)
        XCTAssertTrue(cards.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(cards.count, 1)
        XCTAssertTrue(cards.firstMatch.label.hasPrefix(specific), cards.firstMatch.label)
        capture("Session note cards")
        tap(app.navigationBars["Notas de la sesión"].buttons["BackButton"])
        tap(app.navigationBars["Detalle del entrenamiento"].buttons["BackButton"])

        press("Notas")
        XCTAssertTrue(cards.element(boundBy: 1).waitForExistence(timeout: 5))
        let first = cards.element(boundBy: 0)
        XCTAssertTrue(first.label.hasPrefix(specific) && first.label.contains("Día 1"), first.label)
        XCTAssertTrue(cards.element(boundBy: 1).label.hasPrefix(general))
        capture("History note cards")
        tap(first)
        XCTAssertEqual(app.textViews["Texto de la nota"].value as? String, specific)
    }

    func testHistoryGroupsCompleteAndPartialSessionsByDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        func closeSummary() {
            let bar = app.navigationBars["Resumen del entrenamiento"]
            let done = bar.buttons["Listo"]
            XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
            done.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8), app.debugDescription)
        }
        createDayWithExercises(in: app, names: ["Sentadilla"], sets: 1, spanish: true)
        openWorkoutInSpanish(app)
        press("Completar serie")
        closeSummary()
        press("Día 1")
        tap(app.navigationBars["Entrenar"].buttons["Más"])
        press("Finalizar entrenamiento")
        press("Finalizar entrenamiento")
        closeSummary()

        tap(app.tabBars.buttons["Historial"])
        let cards = app.buttons.matching(identifier: "historySession")
        XCTAssertTrue(cards.element(boundBy: 1).waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "historyDay").count, 1)
        XCTAssertTrue(cards.element(boundBy: 0).label.contains("Parcial"))
        XCTAssertTrue(cards.element(boundBy: 1).label.contains("Completado"))
        let preview = XCTAttachment(screenshot: app.screenshot())
        preview.name = "History cards by day"
        preview.lifetime = .keepAlways
        add(preview)
        tap(cards.element(boundBy: 0))
        XCTAssertTrue(app.staticTexts["Completado parcialmente"].waitForExistence(timeout: 5))
    }

    func testSummaryGroupsMatchingSetsAndRatesExerciseInSpanish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Sentadilla"], sets: 3, spanish: true)
        openWorkoutInSpanish(app)
        press("Completar serie")
        press("Terminar descanso")
        press("Completar serie")
        press("Cerrar")
        tap(app.navigationBars["Entrenar"].buttons["Más"])
        press("Finalizar entrenamiento")
        press("Finalizar entrenamiento")
        func row(_ title: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        }
        XCTAssertTrue(row("2 de 3 series").waitForExistence(timeout: 6))
        XCTAssertTrue(row("Series 1 y 2").label.contains("10"))
        XCTAssertTrue(row("Serie 3").label.contains("Sin realizar"))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Grouped workout summary"
        attachment.lifetime = .keepAlways
        add(attachment)
        press("Difícil")
        XCTAssertTrue(row("Esfuerzo, Difícil").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Fácil"].exists)

        press("Listo")
        tap(app.tabBars.buttons["Historial"])
        let session = app.buttons["historySession"].firstMatch
        XCTAssertTrue(session.waitForExistence(timeout: 5))
        guard let range = session.label.range(of: #"\b0:[0-5][0-9]:[0-5][0-9]\b"#, options: .regularExpression) else {
            XCTFail("Missing h:mm:ss duration in \(session.label)")
            return
        }
        let elapsed = String(session.label[range])
        press("Progreso y récords")
        let card = app.buttons["exerciseProgressCard"]
        XCTAssertTrue(card.waitForExistence(timeout: 5), app.debugDescription)
        for title in ["Sentadilla", "Gym", "Máximo de repeticiones", "10", "reps"] {
            XCTAssertTrue(card.label.contains(title), card.label)
        }
        let progress = XCTAttachment(screenshot: app.screenshot())
        progress.name = "Exercise progress cards"
        progress.lifetime = .keepAlways
        add(progress)
        tap(card)
        XCTAssertTrue(app.navigationBars["Sentadilla"].waitForExistence(timeout: 5))
        let run = app.descendants(matching: .any).matching(identifier: "progressSetRun").firstMatch
        XCTAssertTrue(run.waitForExistence(timeout: 5))
        XCTAssertTrue(run.label.contains("2 series") && run.label.contains("10"), run.label)
        let groupedProgress = XCTAttachment(screenshot: app.screenshot())
        groupedProgress.name = "Grouped progress detail"
        groupedProgress.lifetime = .keepAlways
        add(groupedProgress)
        tap(app.navigationBars["Sentadilla"].buttons["BackButton"])
        tap(app.navigationBars["Progreso y récords"].buttons["BackButton"])
        tap(session)
        XCTAssertTrue(row(elapsed).waitForExistence(timeout: 5))
        for title in ["Previsto", "Registrado", "Series 1 y 2", "Sin realizar", "Difícil"] {
            XCTAssertTrue(row(title).exists, app.debugDescription)
        }
        let detail = XCTAttachment(screenshot: app.screenshot())
        detail.name = "History comparison"
        detail.lifetime = .keepAlways
        add(detail)

    }

    func testHistoryShowsPlannedLoadForCorrectedAndSkippedSets() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Row"], sets: 2)
        press("Row")
        func revealAndPress(_ title: String) {
            let field = button(title, in: app)
            for _ in 0..<5 where !field.isHittable { app.swipeUp() }
            tap(field)
        }
        revealAndPress("Equipment")
        press("Selectorized machine")
        revealAndPress("Usual load")
        press("20 kg")
        tap(app.navigationBars["Usual load"].buttons["BackButton"])
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Complete set")
        press("Correct set")
        let field = app.textFields["Actual load"]
        tap(field)
        let existing = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + "15")
        press("Save")
        press("Close")
        swipeWorkoutRow("Row", in: app)
        press("Skip exercise")
        openWorkoutListMenu(in: app)
        press("Finish workout")
        press("Finish workout")
        closeWorkoutSummary(in: app)
        tap(app.tabBars.buttons["History"])
        tap(app.buttons["historySession"].firstMatch)
        XCTAssertTrue(app.staticTexts["Skipped"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["15 kg"].exists)
        XCTAssertEqual(app.staticTexts.matching(identifier: "20 kg").count, 2)
    }

    func testReadySetKeepsLoadNotesWithLoadAtAccessibilityTextSize() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func reveal(_ element: XCUIElement) {
            for _ in 0..<6 where !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, app.debugDescription)
        }

        createDayWithExercises(in: app, names: ["Sentadilla", "Remo"], sets: 1, spanish: true)
        tap(button("Sentadilla", in: app))
        let perSide = app.switches["Por lado"]
        reveal(perSide)
        tap(perSide.switches.firstMatch)
        for count in [10, 9] {
            let repetitions = app.steppers["Repeticiones: \(count)"]
            reveal(repetitions)
            tap(repetitions.buttons.element(boundBy: 0))
        }
        let addSegment = button("Añadir segmento", in: app)
        reveal(addSegment)
        tap(addSegment)
        let equipment = button("Equipos", in: app)
        reveal(equipment)
        tap(equipment)
        tap(button("Mancuernas", in: app))
        let usualLoad = button("Carga habitual", in: app)
        reveal(usualLoad)
        tap(usualLoad)
        let weight = button("12,5 kg", in: app)
        reveal(weight)
        tap(weight)
        let estimated = app.switches["Carga estimada"]
        for _ in 0..<6 where !estimated.isHittable { app.swipeDown() }
        tap(estimated.switches.firstMatch)
        tap(app.navigationBars["Carga habitual"].buttons["BackButton"])
        tap(app.navigationBars["Editar ejercicio"].buttons["BackButton"])
        openWorkoutInSpanish(app)

        let loadTitle = app.staticTexts["Carga"]
        let repetitionsTitle = app.staticTexts["Repeticiones"]
        XCTAssertTrue(loadTitle.exists && repetitionsTitle.exists, app.debugDescription)
        XCTAssertEqual(loadTitle.frame.midY, repetitionsTitle.frame.midY, accuracy: 1)

        app.terminate()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        tap(button("Continuar entrenamiento", in: app))

        let titles = ["Carga", "12,5 kg", "Por mancuerna", "Carga estimada", "Repeticiones", "8+8", "Por lado"]
        let metrics = titles.map { app.staticTexts[$0] }
        for metric in metrics {
            XCTAssertTrue(metric.waitForExistence(timeout: 5), app.debugDescription)
        }
        for (above, below) in zip(metrics, metrics.dropFirst()) {
            XCTAssertLessThan(above.frame.midY, below.frame.midY, "\(above.label) should be above \(below.label)")
        }

        tap(button("Completar serie", in: app))
        tap(button("Terminar descanso", in: app))
        XCTAssertTrue(app.staticTexts["Sin definir"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["Por mancuerna"].exists)
        XCTAssertFalse(app.staticTexts["Carga estimada"].exists)
    }

    func testUpcomingSetExerciseAndSupersetHeadingsInSpanish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app, names: ["Sentadilla", "Remo", "Press"], sets: 2, spanish: true)
        press("Superseries")
        selectSupersetMembers(in: app, names: ["Remo", "Press"])
        press("Crear superserie")
        openWorkoutInSpanish(app)

        let name = app.staticTexts["workoutSetName"]
        XCTAssertTrue(app.staticTexts["Serie lista"].exists)
        XCTAssertTrue(app.staticTexts["Carga"].exists)
        XCTAssertTrue(app.staticTexts["Repeticiones"].exists)
        press("Completar serie")
        XCTAssertTrue(app.staticTexts["Siguiente serie"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Serie 2 de 2"].exists)
        XCTAssertEqual(name.label, "Sentadilla")
        press("Terminar descanso")
        press("Completar serie")
        XCTAssertTrue(app.staticTexts["Siguiente ejercicio"].firstMatch.exists)
        XCTAssertEqual(name.label, "Remo")
        press("Terminar descanso")
        press("Completar serie")
        XCTAssertTrue(app.staticTexts["Siguiente ejercicio de la superserie"].exists)
        XCTAssertFalse(button("Terminar descanso", in: app).exists)
        XCTAssertEqual(name.label, "Press")
        XCTAssertTrue(app.staticTexts["Superserie · Ronda 1 de 2"].exists)
        press("Completar serie")
        press("Terminar descanso")
        press("Completar serie")
        XCTAssertTrue(app.staticTexts["Siguiente ejercicio de la superserie"].exists)
        XCTAssertTrue(app.staticTexts["Superserie · Ronda 2 de 2"].exists)
        XCTAssertEqual(name.label, "Press")
        press("Completar serie")
    }

    private func openWorkoutInSpanish(_ app: XCUIApplication) {
        activateDayAndOpenTrain(in: app, spanish: true)
        tap(button("Día 1", in: app))
        tap(button("Continuar entrenamiento", in: app))
        allowWorkoutAccessIfRequested(app)
        let complete = button("Completar serie", in: app)
        XCTAssertTrue(complete.wait(for: \.isHittable, toEqual: true, timeout: 15), app.debugDescription)
    }

    func testSupersetRestCardsUpdateTheSelectionSummary() {
        continueAfterFailure = false
        let app = XCUIApplication()
        createDayWithExercises(in: app, names: ["Sentadilla", "Peso muerto rumano"], sets: 3, spanish: true)
        tap(button("Superseries", in: app))
        selectSupersetMembers(in: app, names: ["Sentadilla", "Peso muerto rumano"])
        tap(button("Editar descansos", in: app))

        let inherited = app.staticTexts.matching(identifier: "Se usa el descanso de la rutina.")
        XCTAssertEqual(inherited.count, 2)
        let custom = app.switches.matching(NSPredicate(format: "label CONTAINS[c] %@", "entre rondas")).firstMatch
        custom.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let minutes = app.buttons["durationMinutes"].firstMatch
        tap(minutes)
        tap(app.buttons["3"].firstMatch)
        XCTAssertEqual(inherited.count, 1)
        let rests = XCTAttachment(screenshot: app.screenshot())
        rests.name = "Superset rest cards"
        rests.lifetime = .keepAlways
        add(rests)
        tap(app.navigationBars["Descansos de superserie"].buttons["BackButton"])
        XCTAssertTrue(app.staticTexts["Entre rondas, 3:45"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Después de la superserie, 2:15"].exists)
        let selection = XCTAttachment(screenshot: app.screenshot())
        selection.name = "Superset selection"
        selection.lifetime = .keepAlways
        add(selection)
        tap(button("Editar descansos", in: app))
        custom.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(inherited.count, 2)
        XCTAssertFalse(minutes.exists)
    }

    func testPartialSupersetIdentifiesEachVisibleMember() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }

        createDayWithExercises(in: app, names: ["Row", "Press", "Curl"], sets: 1)
        press("Supersets")
        selectSupersetMembers(in: app)
        press("Create superset")
        activateDayAndOpenTrain(in: app)
        press("Day 1")

        func verifyMembership() {
            XCTAssertEqual(app.staticTexts["Row"].value as? String, "Superset")
            XCTAssertEqual(app.staticTexts["Press"].value as? String, "Superset")
            XCTAssertNotEqual(app.staticTexts["Curl"].value as? String, "Superset")
        }
        verifyMembership()
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Partial superset in workout list"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        press("Edit")
        verifyMembership()
        press("Done")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Complete set")
        press("Close")
        app.switches["Hide completed"].coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["Row"].waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["Press"].value as? String, "Superset")
        XCTAssertNotEqual(app.staticTexts["Curl"].value as? String, "Superset")
    }

    func testCreateUsualSupersetAndDissolveForThisWorkout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }

        createDayWithExercises(in: app)
        press("Supersets")
        selectSupersetMembers(in: app)
        press("Create superset")
        activateDayAndOpenTrain(in: app)
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        XCTAssertTrue(app.staticTexts["Superset · Round 1 of 4"].waitForExistence(timeout: 5))
        press("Complete set")
        XCTAssertTrue(app.staticTexts["Press"].exists)
        XCTAssertFalse(button("End rest", in: app).exists)
        press("Close")
        openWorkoutListMenu(in: app)
        press("Supersets")
        press("Dissolve superset")
        press("This workout only")
        press("Continue workout")
        XCTAssertTrue(app.staticTexts["Row"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Set 2 of 4"].exists)
        XCTAssertFalse(app.staticTexts["Superset · Round 2 of 4"].exists)
    }

    func testSavingMoreSupersetRoundsRemovesTheReadyExercisesSuggestion() {
        continueAfterFailure = false
        let app = XCUIApplication()
        func press(_ title: String) { tap(button(title, in: app)) }
        createDayWithExercises(in: app)
        activateDayAndOpenTrain(in: app)
        for session in 1...2 {
            press("Day 1")
            press("Continue workout")
            if session == 1 { allowWorkoutAccessIfRequested(app) }
            press("Complete set")
            press("Close")
            openWorkoutListMenu(in: app)
            press("Finish workout")
            press("Finish workout")
            let easy = app.buttons["Easy"].firstMatch
            XCTAssertTrue(easy.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
            easy.tap()
            XCTAssertTrue(easy.waitForNonExistence(timeout: 5), app.debugDescription)
            closeWorkoutSummary(in: app)
        }
        press("Day 1")
        press("Continue workout")
        let suggestion = button("Continue with current values", in: app)
        app.swipeUp()
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5), app.debugDescription)
        tap(suggestion)
        press("Close")
        press("Continue workout")
        app.swipeUp()
        XCTAssertFalse(suggestion.exists)
        tap(app.navigationBars["Day 1"].buttons["Close"])
        openWorkoutListMenu(in: app)
        press("Finish workout")
        press("Finish workout")
        closeWorkoutSummary(in: app)
        press("Day 1")
        press("Continue workout")
        app.swipeUp()
        XCTAssertTrue(suggestion.waitForExistence(timeout: 5), app.debugDescription)
        press("Close")
        openWorkoutListMenu(in: app)
        press("Supersets")
        selectSupersetMembers(in: app)
        tap(app.steppers["supersetRounds"].buttons.element(boundBy: 1))
        press("Create superset")
        press("Save as usual")
        press("Continue workout")
        XCTAssertTrue(app.staticTexts["Superset · Round 1 of 5"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Row"].exists)
        app.swipeUp()
        XCTAssertTrue(suggestion.waitForNonExistence(timeout: 5), app.debugDescription)
    }

    private func closeWorkoutSummary(in app: XCUIApplication) {
        let bar = app.navigationBars["Workout summary"]
        let done = bar.buttons["Done"]
        XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        done.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8), app.debugDescription)
    }

    private func createDayWithExercises(
        in app: XCUIApplication, rowGroup: String? = nil, names: [String] = ["Row", "Press"], sets: Int = 4,
        spanish: Bool = false
    ) {
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        launch(app, spanish: spanish)
        press(spanish ? "Ajustes" : "Settings")
        XCTAssertTrue(
            app.staticTexts[spanish ? "No hay un gimnasio configurado" : "No gym configured"].waitForExistence(
                timeout: 5), app.debugDescription)
        press(spanish ? "Añadir gimnasio" : "Add gym")
        enter("Gym", in: app.textFields[spanish ? "Nombre del gimnasio" : "Gym name"])
        press(spanish ? "Guardar" : "Save")
        press(spanish ? "Rutinas" : "Routines")
        press(spanish ? "Añadir rutina" : "Add routine")
        if sets < 4 { reduceRoutineSets(to: sets, in: app, spanish: spanish) }
        press(spanish ? "Añadir día" : "Add day")
        for name in names {
            press(spanish ? "Añadir ejercicio" : "Add exercise")
            let field = app.textFields[spanish ? "Nombre del ejercicio" : "Exercise name"]
            tap(field)
            if !app.keyboards.firstMatch.waitForExistence(timeout: 2) { tap(field) }
            field.typeText(name + "\n")
            if name == "Row", let rowGroup {
                let details = spanish ? "Detalles del ejercicio" : "Exercise details"
                press(details)
                press("Create group…")
                let field = app.alerts.textFields["Group name"]
                tap(field)
                field.typeText(rowGroup)
                tap(app.alerts.buttons[spanish ? "Guardar" : "Save"])
                tap(app.navigationBars[details].buttons["BackButton"])
            }
            tap(app.navigationBars[spanish ? "Editar ejercicio" : "Edit exercise"].buttons["BackButton"])
        }
    }

    private func openWorkoutListMenu(in app: XCUIApplication) {
        let more = app.navigationBars["Train"].buttons["More"]
        XCTAssertTrue(more.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        more.tap()
    }

    private func swipeWorkoutRow(_ name: String, in app: XCUIApplication) {
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.5))
        start.press(forDuration: 0.12, thenDragTo: end)
    }

    private func selectSupersetMembers(in app: XCUIApplication, names: [String] = ["Row", "Press"]) {
        for name in names {
            let member = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            tap(member)
            XCTAssertTrue(member.wait(for: \.isSelected, toEqual: true, timeout: 5), member.debugDescription)
        }
    }

    private func activateDayAndOpenTrain(in app: XCUIApplication, spanish: Bool = false) {
        tap(app.navigationBars[spanish ? "Editar día" : "Edit day"].buttons["BackButton"])
        let activate = button(spanish ? "Guardar y activar" : "Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons[spanish ? "Más" : "More"]) }
        tap(activate)
        XCTAssertTrue(
            app.navigationBars[spanish ? "Editar rutina" : "Edit routine"].waitForNonExistence(timeout: 8),
            app.debugDescription)
        tap(app.tabBars.buttons[spanish ? "Entrenar" : "Train"])
        XCTAssertTrue(
            app.navigationBars[spanish ? "Entrenar" : "Train"].waitForExistence(timeout: 5), app.debugDescription)
    }

    private func reduceRoutineSets(to sets: Int, in app: XCUIApplication, spanish: Bool) {
        tap(app.buttons["routineDefaults"])
        for _ in sets..<4 {
            tap(app.steppers["routineSetCount"].buttons.element(boundBy: 0))
        }
        tap(app.navigationBars[spanish ? "Series y descansos" : "Sets and rest"].buttons["BackButton"])
    }

    private func openSetSettings(in app: XCUIApplication, spanish: Bool) {
        let link = button(spanish ? "Series y descansos" : "Sets and rest", in: app)
        for _ in 0..<5 where !link.isHittable { app.swipeUp() }
        tap(link)
    }

    private func verifyCustomSetCount(spanish: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        app.launchEnvironment["HOTFACE_UI_TEST_ROUTINE_DATE"] = "2026-11-15T12:00:00Z"
        func label(_ english: String, _ spanishLabel: String) -> String { spanish ? spanishLabel : english }
        func press(_ title: String) { tap(button(title, in: app)) }
        func count(_ value: Int) -> String { label("Sets: \(value)", "Series: \(value)") }
        func adjust(_ direction: Int, from value: Int) {
            tap(app.steppers[count(value)].buttons.element(boundBy: direction > 0 ? 1 : 0))
        }
        let toggle = app.switches[label("Custom set count", "Personalizar número de series")]
        func switchCustomCount() { tap(toggle.switches.firstMatch) }
        let editExercise = label("Edit exercise", "Editar ejercicio")
        let editDay = label("Edit day", "Editar día")
        let month = label("November 2026", "Noviembre de 2026")

        launch(app, spanish: spanish)
        press(label("Settings", "Ajustes"))
        press(label("Add gym", "Añadir gimnasio"))
        enter("Gym", in: app.textFields[label("Gym name", "Nombre del gimnasio")])
        press(label("Save", "Guardar"))
        press(label("Routines", "Rutinas"))
        press(label("Add routine", "Añadir rutina"))
        tap(app.buttons["routineDefaults"])
        let routineSets = app.steppers["routineSetCount"]
        XCTAssertTrue(routineSets.waitForExistence(timeout: 5), app.debugDescription)
        tap(routineSets.buttons.element(boundBy: 1))
        tap(app.buttons.matching(identifier: "durationMinutes").element(boundBy: 0))
        press("3")
        tap(app.buttons.matching(identifier: "durationMinutes").element(boundBy: 1))
        press("4")
        tap(app.navigationBars[label("Sets and rest", "Series y descansos")].buttons["BackButton"])
        let defaults = app.buttons["routineDefaults"]
        XCTAssertTrue(defaults.label.contains("3:45"), defaults.label)
        XCTAssertTrue(defaults.label.contains("4:15"), defaults.label)
        press(label("Add day", "Añadir día"))
        press(label("Add exercise", "Añadir ejercicio"))
        enter("Squat", in: app.textFields[label("Exercise name", "Nombre del ejercicio")])
        let initialReps = app.steppers[label("Reps: 10", "Repeticiones: 10")]
        for _ in 0..<5 where !initialReps.isHittable { app.swipeUp() }
        tap(initialReps.buttons.element(boundBy: 0))

        openSetSettings(in: app, spanish: spanish)
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.steppers[count(5)].exists)
        XCTAssertFalse(app.staticTexts[count(5)].exists)
        switchCustomCount()
        for _ in 0..<4 where !app.steppers[count(5)].exists { app.swipeUp() }
        XCTAssertTrue(app.steppers[count(5)].exists, app.debugDescription)
        adjust(1, from: 5)
        XCTAssertTrue(app.steppers[count(6)].exists)
        adjust(-1, from: 6)
        XCTAssertTrue(app.steppers[count(5)].exists)
        switchCustomCount()
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.steppers[count(5)].exists)
        tap(app.navigationBars[label("Sets and rest", "Series y descansos")].buttons["BackButton"])
        tap(app.navigationBars[editExercise].buttons["BackButton"])
        tap(app.navigationBars[editDay].buttons["BackButton"])
        let activate = button(label("Save and activate", "Guardar y activar"), in: app)
        if !activate.exists { tap(app.navigationBars.buttons[label("More", "Más")]) }
        tap(activate)

        app.terminate()
        launch(app, spanish: spanish)
        press(label("Routines", "Rutinas"))
        press(month)
        XCTAssertTrue(defaults.label.contains("3:45"), defaults.label)
        XCTAssertTrue(defaults.label.contains("4:15"), defaults.label)
        tap(defaults)
        tap(app.buttons.matching(identifier: "durationSeconds").element(boundBy: 1))
        press("20")
        tap(routineSets.buttons.element(boundBy: 1))
        let restCapture = XCTAttachment(screenshot: app.screenshot())
        restCapture.name = "Routine rest controls"
        restCapture.lifetime = .keepAlways
        add(restCapture)
        let settingsBar = app.navigationBars[label("Sets and rest", "Series y descansos")]
        tap(settingsBar.buttons["BackButton"])
        XCTAssertTrue(settingsBar.waitForNonExistence(timeout: 5))
        XCTAssertTrue(defaults.label.contains("3:45"), defaults.label)
        XCTAssertTrue(defaults.label.contains("4:20"), defaults.label)
        let summaryCapture = XCTAttachment(screenshot: app.screenshot())
        summaryCapture.name = "Routine editor summary"
        summaryCapture.lifetime = .keepAlways
        add(summaryCapture)
        press(label("Day 1", "Día 1"))
        press("Squat")
        let savedReps = app.steppers[label("Reps: 9", "Repeticiones: 9")]
        for _ in 0..<5 where !savedReps.isHittable { app.swipeUp() }
        XCTAssertTrue(savedReps.exists, app.debugDescription)

        openSetSettings(in: app, spanish: spanish)
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.steppers[count(6)].exists)
        switchCustomCount()
        for _ in 0..<4 where !app.steppers[count(6)].exists { app.swipeUp() }
        XCTAssertTrue(app.steppers[count(6)].exists, app.debugDescription)
    }

    func testFailureSegmentReopensInBothLanguages() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        app.launchEnvironment["HOTFACE_UI_TEST_ROUTINE_DATE"] = "2026-11-15T12:00:00Z"
        func press(_ title: String) { tap(button(title, in: app)) }
        func failureOption(spanish: Bool) -> XCUIElement {
            let option = app.buttons["segmentType.toFailure"]
            for _ in 0..<4 where !option.exists || !option.isHittable { app.swipeUp() }
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            XCTAssertEqual(option.label, spanish ? "Fallo" : "To failure")
            return option
        }

        launch(app, spanish: false)
        press("Settings")
        press("Add gym")
        enter("Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Routines")
        press("Add routine")
        press("Add day")
        press("Add exercise")
        enter("Push-up", in: app.textFields["Exercise name"])
        let option = failureOption(spanish: false)
        tap(app.buttons["segmentType.seconds"])
        XCTAssertTrue(app.buttons["durationSeconds"].exists)
        tap(app.buttons["segmentType.repetitions"])
        XCTAssertTrue(app.steppers["Reps: 10"].exists)
        XCTAssertFalse(app.buttons["durationSeconds"].exists)
        tap(app.buttons["segmentType.seconds"])
        tap(option)
        XCTAssertTrue(option.isSelected)
        XCTAssertFalse(app.steppers["Reps: 10"].exists)
        XCTAssertFalse(app.buttons["durationSeconds"].exists)
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)

        func verifySavedFailure(spanish: Bool) {
            press("November 2026")
            press("Day 1")
            let row = button("Push-up", in: app)
            XCTAssertTrue(row.label.contains(spanish ? "4 × Fallo" : "4 × To failure"), row.label)
            if spanish {
                let capture = XCTAttachment(screenshot: app.screenshot())
                capture.name = "Edit day with a failure exercise"
                capture.lifetime = .keepAlways
                add(capture)
            }
            press("Push-up")
            XCTAssertTrue(failureOption(spanish: spanish).isSelected)
            XCTAssertFalse(app.steppers[spanish ? "Repeticiones: 10" : "Reps: 10"].exists)
        }

        verifySavedFailure(spanish: false)
        app.terminate()
        launch(app, spanish: true)
        press("Rutinas")
        verifySavedFailure(spanish: true)

        let perSide = app.switches["Por lado"]
        let seconds = app.buttons["segmentType.seconds"]
        let gap = seconds.frame.minY - perSide.frame.maxY
        for kind in ["seconds", "toFailure", "repetitions"] {
            let option = app.buttons["segmentType.\(kind)"]
            tap(option)
            XCTAssertTrue(option.isSelected)
            XCTAssertEqual(option.frame.minY - perSide.frame.maxY, gap, accuracy: 1)
            let capture = XCTAttachment(screenshot: app.screenshot())
            capture.name = "Segment-\(kind)"
            capture.lifetime = .keepAlways
            add(capture)
        }
    }

    func testTrainCompletesSavedSetToFailureWithOneTap() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<5 where !element.exists || !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.exists && element.isHittable, app.debugDescription)
        }
        func containsText(_ value: String) -> XCUIElement {
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
        }

        launch(app, spanish: false)
        press("Settings")
        press("Add gym")
        enter("Workout Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Routines")
        press("Add routine")
        press("Add day")
        press("Add exercise")
        enter("Push-up", in: app.textFields["Exercise name"])
        press("Exercise details")
        let instructions = app.descendants(matching: .any).matching(identifier: "Instructions (optional)")
            .matching(
                NSPredicate(
                    format: "elementType IN %@",
                    [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue])
            )
            .firstMatch
        reveal(instructions)
        instructions.tap()
        instructions.typeText("Slow lowering")
        enter("A7", in: app.textFields["Station (optional)"])
        tap(app.navigationBars["Exercise details"].buttons["BackButton"])
        reveal(app.buttons["segmentType.toFailure"])
        tap(app.buttons["segmentType.toFailure"])
        reveal(button("Equipment", in: app))
        press("Equipment")
        reveal(button("Bodyweight", in: app))
        press("Bodyweight")
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)

        press("Train")
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        for text in ["Push-up", "A7", "Bodyweight", "Slow lowering", "To failure", "Set 1 of 4"] {
            XCTAssertTrue(containsText(text).waitForExistence(timeout: 5), app.debugDescription)
        }
        press("Complete set")
        XCTAssertTrue(containsText("Set 1 completed").waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(containsText("Set 2 of 4").exists)
        XCTAssertTrue(containsText("Rest").exists)
        XCTAssertTrue(button("End rest", in: app).exists)
        XCTAssertFalse(app.textFields["Actual repetitions"].exists)
        XCTAssertFalse(button("Complete set", in: app).exists)

        press("Correct set")
        let count = app.textFields["Actual repetitions"]
        tap(count)
        count.typeText("12")
        press("Save")
        app.terminate()
        launch(app, spanish: false)
        XCTAssertTrue(button("Continue workout", in: app).waitForExistence(timeout: 15), app.debugDescription)
        press("Continue workout")
        XCTAssertTrue(containsText("Set 1 completed").waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(containsText("Set 2 of 4").exists)
        press("End rest")
        XCTAssertTrue(containsText("Set ready").waitForExistence(timeout: 5))
        XCTAssertTrue(button("Complete set", in: app).exists)
        XCTAssertFalse(containsText("Set 2 completed").exists)
        press("Complete set")
        press("Close")
        openWorkoutListMenu(in: app)
        press("Finish workout")
        press("Finish workout")
        XCTAssertTrue(containsText("Partially completed").waitForExistence(timeout: 5))
        XCTAssertTrue(containsText("12 reps").exists)
        press("Done")
        XCTAssertFalse(button("Continue workout", in: app).exists)
        press("History")
        let historyRow = app.buttons["historySession"].firstMatch
        let label = historyRow.label
        guard let range = label.range(of: #"\b[0-9]+:[0-5][0-9]:[0-5][0-9]\b"#, options: .regularExpression) else {
            XCTFail("Missing h:mm:ss duration in \(label)")
            return
        }
        let elapsed = String(label[range])
        tap(historyRow)
        XCTAssertTrue(containsText(elapsed).waitForExistence(timeout: 5), app.debugDescription)
        for text in ["Planned", "Recorded", "12 reps", "To failure · Reps unspecified"] {
            XCTAssertTrue(containsText(text).waitForExistence(timeout: 5), app.debugDescription)
        }

    }

    func testWorkoutCardShowsTheCurrentSetAndRestOnTheSystemCoverSheet() {
        continueAfterFailure = false
        let app = XCUIApplication()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let name = "Lock Screen Row"
        func showCard() {
            XCUIDevice.shared.press(.home)
            let top = springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.005))
            top.press(
                forDuration: 0.1, thenDragTo: springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: 0.85))
            )
            let card = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", name))
                .firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 12), springboard.debugDescription)
        }
        createDayWithExercises(in: app, names: [name], sets: 2)
        activateDayAndOpenTrain(in: app)
        tap(button("Day 1", in: app))
        XCTAssertTrue(button("Continue workout", in: app).waitForExistence(timeout: 5))
        showCard()
        app.activate()
        tap(button("Continue workout", in: app))
        allowWorkoutAccessIfRequested(app)
        tap(button("Complete set", in: app))
        XCTAssertTrue(button("End rest", in: app).waitForExistence(timeout: 5))
        tap(app.navigationBars["Day 1"].buttons["More"])
        tap(button("Show on Lock Screen", in: app))
        showCard()
        let next = springboard.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", "Set 2 of 2")
        ).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 8), springboard.debugDescription)
    }

    func testTimedSetResumesAfterRelaunchAndFinishesEarly() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        launch(app, spanish: false)
        press("Settings")
        press("Add gym")
        enter("Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Routines")
        press("Add routine")
        press("Add day")
        press("Add exercise")
        enter("Plank", in: app.textFields["Exercise name"])
        let seconds = app.buttons["segmentType.seconds"]
        for _ in 0..<5 where !seconds.isHittable { app.swipeUp() }
        tap(seconds)
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)

        press("Train")
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        verifyActiveHealthSession(in: app, spanish: false)
        XCTAssertTrue(app.staticTexts["Duration"].exists)
        press("Start set")
        XCTAssertTrue(app.staticTexts["preparationCountdown"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Hold 1 of 1"].waitForExistence(timeout: 5))
        press("Pause")
        XCTAssertTrue(app.staticTexts["Paused"].waitForExistence(timeout: 2))
        press("Close")
        previewExercise("Plank", in: app)
        for title in ["Select exercise", "Postpone exercise", "Skip exercise", "Restore exercise"] {
            XCTAssertFalse(button(title, in: app).exists)
        }
        press("Close")
        app.terminate()
        app.launchArguments = [
            "-AppleLanguages", "(es)", "-AppleLocale", "es_CR",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL",
        ]
        app.launch()
        press("Continuar entrenamiento")
        XCTAssertTrue(app.staticTexts["En pausa"].waitForExistence(timeout: 5))

        press("Reanudar")
        XCTAssertTrue(app.staticTexts["preparationCountdown"].waitForExistence(timeout: 2))
        let preparation = XCTAttachment(screenshot: app.screenshot())
        preparation.name = "Preparation at accessibility text size"
        preparation.lifetime = .keepAlways
        add(preparation)
        XCTAssertTrue(app.staticTexts["Sostenimiento 1 de 1"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["activeHoldCountdown"].exists)
        let activeHold = XCTAttachment(screenshot: app.screenshot())
        activeHold.name = "Active hold"
        activeHold.lifetime = .keepAlways
        add(activeHold)
        press("Terminar serie antes de tiempo")
        XCTAssertTrue(app.staticTexts["Serie 1 completada"].waitForExistence(timeout: 5))
        press("Terminar descanso")
        XCTAssertTrue(app.staticTexts["Serie 2 de 4"].waitForExistence(timeout: 5))
        verifyActiveHealthSession(in: app, spanish: true)
        let start = button("Iniciar serie", in: app)
        XCTAssertTrue(start.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        tap(start)
        XCTAssertTrue(app.staticTexts["preparationCountdown"].waitForExistence(timeout: 2))
        press("Cerrar")
        XCTAssertTrue(button("Continuar entrenamiento", in: app).isHittable)
        XCTAssertTrue(button("Editar", in: app).waitForExistence(timeout: 20))
    }

    func testTimedHoldsWaitForManualRestartAndSecondSide() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        func press(_ title: String) { tap(button(title, in: app)) }
        func reveal(_ element: XCUIElement) {
            for _ in 0..<5 where !element.exists || !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.isHittable, app.debugDescription)
        }
        launch(app, spanish: false)
        press("Settings")
        press("Add gym")
        enter("Gym", in: app.textFields["Gym name"])
        press("Save")
        press("Routines")
        press("Add routine")
        press("Add day")
        press("Add exercise")
        enter("Side plank", in: app.textFields["Exercise name"])
        let perSide = app.switches["Per side"]
        reveal(perSide)
        perSide.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let seconds = app.buttons["segmentType.seconds"]
        reveal(seconds)
        tap(seconds)
        let add = button("Add segment", in: app)
        reveal(add)
        tap(add)
        let restart = app.switches["Start next hold automatically"]
        reveal(restart)
        XCTAssertEqual(restart.value as? String, "0")
        let pause = app.buttons.matching(identifier: "durationSeconds").matching(
            NSPredicate(format: "label == %@", "Seconds, 0")
        ).firstMatch
        XCTAssertTrue(pause.exists, app.debugDescription)
        tap(pause)
        press("1")
        tap(app.navigationBars["Edit exercise"].buttons["BackButton"])
        tap(app.navigationBars["Edit day"].buttons["BackButton"])
        let activate = button("Save and activate", in: app)
        if !activate.exists { tap(app.navigationBars.buttons["More"]) }
        tap(activate)
        press("Train")
        press("Day 1")
        press("Continue workout")
        allowWorkoutAccessIfRequested(app)
        press("Start set")
        XCTAssertTrue(app.staticTexts["Side 1 of 2"].waitForExistence(timeout: 5))
        let next = button("Start next hold", in: app)
        XCTAssertTrue(next.waitForExistence(timeout: 20))
        let enabled = expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: next)
        wait(for: [enabled], timeout: 5)
        tap(next)
        XCTAssertTrue(app.staticTexts["Hold 2 of 2"].waitForExistence(timeout: 5))
        XCTAssertTrue(button("Start second side", in: app).waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["Rest"].exists)
        press("Start second side")
        press("Finish set early")
        XCTAssertTrue(app.staticTexts["Set 1 completed"].waitForExistence(timeout: 5))
        press("Close")
    }

    private func verifyActiveHealthSession(in app: XCUIApplication, spanish: Bool) {
        let more = app.navigationBars["Day 1"].buttons[spanish ? "Más" : "More"]
        let available = expectation(for: NSPredicate(format: "hittable == true"), evaluatedWith: more)
        wait(for: [available], timeout: 8)
        tap(more)
        XCTAssertTrue(
            app.descendants(matching: .any)[spanish ? "Sesión de Salud activa" : "Health session active"].firstMatch
                .waitForExistence(timeout: 5))
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.8)).tap()
    }

    private func allowWorkoutAccessIfRequested(_ app: XCUIApplication) {
        let workouts = app.switches["UIA.Health.Write.Workouts.SwitchCell.Switch"]
        if workouts.waitForExistence(timeout: 5) {
            if workouts.value as? String == "0" { workouts.tap() }
            tap(app.buttons["UIA.Health.Allow.Button"])
            XCTAssertTrue(workouts.waitForNonExistence(timeout: 8))
        }
    }

    private func launch(_ app: XCUIApplication, spanish: Bool) {
        app.launchArguments = [
            "-AppleLanguages", spanish ? "(es)" : "(en)", "-AppleLocale", spanish ? "es_CR" : "en_US",
        ]
        app.launch()
    }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 8), file: file, line: line)
        element.tap()
    }

    private func button(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", title, title + ","))
            .firstMatch
    }

    private func enter(_ text: String, in field: XCUIElement, replacing existing: String = "") {
        tap(field)
        if !existing.isEmpty {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        field.typeText(text + "\n")
    }

    private func verifySuggestedNames(spanish: Bool) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        app.launchEnvironment["HOTFACE_UI_TEST_ROUTINE_DATE"] = "2026-11-15T12:00:00Z"
        func label(_ english: String, _ spanishLabel: String) -> String { spanish ? spanishLabel : english }
        func press(_ title: String) { tap(button(title, in: app)) }
        let routineName = app.textFields[label("Routine name", "Nombre de la rutina")]
        let dayName = app.textFields[label("Day name", "Nombre del día")]
        let exerciseName = app.textFields[label("Exercise name", "Nombre del ejercicio")]
        let editDay = label("Edit day", "Editar día")
        let editExercise = label("Edit exercise", "Editar ejercicio")
        let addRoutine = label("Add routine", "Añadir rutina")
        let addDay = label("Add day", "Añadir día")
        let save = label("Save", "Guardar")
        let month = label("November 2026", "Noviembre de 2026")
        let dayOne = label("Day 1", "Día 1")
        let dayTwo = label("Day 2", "Día 2")
        let setCount = app.switches[label("Custom set count", "Personalizar número de series")]
        let restBetween = app.switches[label("Custom rest between sets", "Personalizar descanso entre series")]
        let restAfter = app.switches[label("Custom rest after exercise", "Personalizar descanso tras el ejercicio")]
        let perSide = app.switches[label("Per side", "Por lado")]
        let addSegment = button(label("Add segment", "Añadir segmento"), in: app)
        func reveal(_ element: XCUIElement) {
            for _ in 0..<6 where !element.exists || !element.isHittable {
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.79)).press(
                    forDuration: 0.05,
                    thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.54)))
            }
            XCTAssertTrue(element.exists && element.isHittable, app.debugDescription)
        }
        func enable(_ toggle: XCUIElement) {
            tap(toggle.switches.firstMatch)
            XCTAssertEqual(toggle.value as? String, "1")
        }
        func configureSegmentsAndOverrides() {
            openSetSettings(in: app, spanish: spanish)
            reveal(restBetween)
            enable(restBetween)
            XCTAssertEqual(setCount.value as? String, "0")
            reveal(restAfter)
            XCTAssertEqual(restAfter.value as? String, "0")
            enable(restAfter)
            XCTAssertEqual(restBetween.value as? String, "1")
            for _ in 0..<4 where !setCount.isHittable { app.swipeDown() }
            enable(setCount)
            tap(app.navigationBars[label("Sets and rest", "Series y descansos")].buttons["BackButton"])
            for _ in 0..<4 where !perSide.isHittable { app.swipeDown() }
            reveal(perSide)
            enable(perSide)
            reveal(addSegment)
            tap(addSegment)
            XCTAssertEqual(app.buttons.matching(identifier: "segmentType.repetitions").count, 2)
            XCTAssertEqual(app.switches.matching(identifier: label("Per side", "Por lado")).count, 1)
        }
        func finishDay(_ exercise: String) {
            press(label("Add exercise", "Añadir ejercicio"))
            enter(exercise, in: exerciseName)
            if exercise == "Squat" { configureSegmentsAndOverrides() }
            tap(app.navigationBars[editExercise].buttons["BackButton"])
            tap(app.navigationBars[editDay].buttons["BackButton"])
        }
        func saveAndActivate() {
            let activate = button(label("Save and activate", "Guardar y activar"), in: app)
            if !activate.exists { tap(app.navigationBars.buttons[label("More", "Más")]) }
            tap(activate)
        }

        launch(app, spanish: spanish)
        press(label("Settings", "Ajustes"))
        press(label("Add gym", "Añadir gimnasio"))
        enter("Gym", in: app.textFields[label("Gym name", "Nombre del gimnasio")])
        press(save)
        press(label("Routines", "Rutinas"))
        press(addRoutine)
        XCTAssertEqual(routineName.value as? String, month)
        press(addDay)
        XCTAssertEqual(dayName.value as? String, dayOne)
        enter("Pierna", in: dayName, replacing: dayOne)
        finishDay("Squat")
        press(addDay)
        XCTAssertEqual(dayName.value as? String, dayTwo)
        finishDay("Curl")
        saveAndActivate()

        app.terminate()
        launch(app, spanish: spanish)
        press(label("Routines", "Rutinas"))
        press(month)
        XCTAssertTrue(button("Pierna", in: app).exists)
        XCTAssertTrue(button(dayTwo, in: app).exists)
        press("Pierna")
        press("Squat")
        openSetSettings(in: app, spanish: spanish)
        for toggle in [setCount, restBetween, restAfter] {
            reveal(toggle)
            XCTAssertEqual(toggle.value as? String, "1")
        }
        tap(app.navigationBars[label("Sets and rest", "Series y descansos")].buttons["BackButton"])
        for _ in 0..<4 where !perSide.isHittable { app.swipeDown() }
        XCTAssertEqual(perSide.value as? String, "1")
        reveal(addSegment)
        XCTAssertEqual(app.buttons.matching(identifier: "segmentType.repetitions").count, 2)
        tap(app.navigationBars[editExercise].buttons["BackButton"])
        tap(app.navigationBars[editDay].buttons["BackButton"])
        let mixedCaseName = "fuerza A con un nombre de rutina bastante largo"
        enter(mixedCaseName, in: routineName, replacing: month)
        press(save)

        press(addRoutine)
        press(addDay)
        XCTAssertEqual(dayName.value as? String, dayOne)
        tap(app.navigationBars[editDay].buttons["BackButton"])
        press(label("Cancel", "Cancelar"))

        let original = button(mixedCaseName, in: app)
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertGreaterThan(original.frame.width, app.frame.width * 0.75)
        XCTAssertFalse(button(label("Routine actions", "Acciones de la rutina"), in: app).exists)
        original.swipeLeft()
        press(label("Archive routine", "Archivar rutina"))
        XCTAssertTrue(app.staticTexts[label("Archive routine?", "¿Archivar la rutina?")].exists)
        press(label("Cancel", "Cancelar"))
        tap(original)
        XCTAssertEqual(routineName.value as? String, mixedCaseName)
        press(label("Cancel", "Cancelar"))
        original.swipeLeft()
        press(label("Copy routine", "Copiar rutina"))
        let copyName = label("Copy of ", "Copia de ") + mixedCaseName
        XCTAssertEqual(routineName.value as? String, copyName)
        saveAndActivate()

        app.terminate()
        launch(app, spanish: spanish)
        press(label("Routines", "Rutinas"))
        let activeCard = button(copyName, in: app)
        XCTAssertTrue(activeCard.waitForExistence(timeout: 8))
        let summary = activeCard.value as? String ?? ""
        for part in [
            label("Active routine", "Rutina activa"), label("2 days", "2 días"), label("2 exercises", "2 ejercicios"),
            "Pierna", dayTwo,
        ] {
            XCTAssertTrue(summary.contains(part), summary)
        }
        let capture = XCTAttachment(screenshot: app.screenshot())
        capture.name = "Active and archived routines"
        capture.lifetime = .keepAlways
        add(capture)
        press(label("Copy routine", "Copiar rutina"))
        XCTAssertEqual(routineName.value as? String, copyName)
        press(label("Cancel", "Cancelar"))
        tap(activeCard)
        XCTAssertEqual(routineName.value as? String, copyName)
    }
}
