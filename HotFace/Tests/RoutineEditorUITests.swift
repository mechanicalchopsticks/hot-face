import XCTest

@MainActor
final class RoutineEditorUITests: WorkoutUITestCase {
    func testSuggestedNamesInEnglish() { verifySuggestedNames(spanish: false) }

    func testSuggestedNamesInSpanish() { verifySuggestedNames(spanish: true) }

    func testCustomSetCountInEnglish() { verifyCustomSetCount(spanish: false) }

    func testCustomSetCountInSpanish() { verifyCustomSetCount(spanish: true) }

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
