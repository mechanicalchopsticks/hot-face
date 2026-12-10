import XCTest

@MainActor
final class WorkoutSessionUITests: WorkoutUITestCase {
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
        // Dismiss the system cover sheet before directing taps back to the app.
        XCUIDevice.shared.press(.home)
        app.activate()
        let resume = button("Continue workout", in: app)
        XCTAssertTrue(resume.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        resume.tap()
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
}
