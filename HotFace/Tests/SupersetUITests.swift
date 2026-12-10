import XCTest

@MainActor
final class SupersetUITests: WorkoutUITestCase {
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
}
