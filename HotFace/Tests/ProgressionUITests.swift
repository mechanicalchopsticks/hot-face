import XCTest

@MainActor
final class ProgressionUITests: WorkoutUITestCase {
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
}
