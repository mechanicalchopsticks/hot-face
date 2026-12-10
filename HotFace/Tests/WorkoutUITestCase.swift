import XCTest

@MainActor
class WorkoutUITestCase: XCTestCase {
    func previewExercise(_ name: String, in app: XCUIApplication) {
        app.staticTexts[name].firstMatch.press(forDuration: 0.8)
        XCTAssertTrue(app.navigationBars["Exercise details"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["exercisePeekName"].label, name)
    }

    func openWorkoutInSpanish(_ app: XCUIApplication) {
        activateDayAndOpenTrain(in: app, spanish: true)
        tap(button("Día 1", in: app))
        tap(button("Continuar entrenamiento", in: app))
        allowWorkoutAccessIfRequested(app)
        let complete = button("Completar serie", in: app)
        XCTAssertTrue(complete.wait(for: \.isHittable, toEqual: true, timeout: 15), app.debugDescription)
    }

    func closeWorkoutSummary(in app: XCUIApplication) {
        let bar = app.navigationBars["Workout summary"]
        let done = bar.buttons["Done"]
        XCTAssertTrue(done.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        done.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8), app.debugDescription)
    }

    func createDayWithExercises(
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

    func openWorkoutListMenu(in app: XCUIApplication) {
        let more = app.navigationBars["Train"].buttons["More"]
        XCTAssertTrue(more.wait(for: \.isHittable, toEqual: true, timeout: 8), app.debugDescription)
        more.tap()
    }

    func swipeWorkoutRow(_ name: String, in app: XCUIApplication) {
        let row = app.cells.containing(.staticText, identifier: name).firstMatch
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.23, dy: 0.5))
        start.press(forDuration: 0.12, thenDragTo: end)
    }

    func selectSupersetMembers(in app: XCUIApplication, names: [String] = ["Row", "Press"]) {
        for name in names {
            let member = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            tap(member)
            XCTAssertTrue(member.wait(for: \.isSelected, toEqual: true, timeout: 5), member.debugDescription)
        }
    }

    func activateDayAndOpenTrain(in app: XCUIApplication, spanish: Bool = false) {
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

    func reduceRoutineSets(to sets: Int, in app: XCUIApplication, spanish: Bool) {
        tap(app.buttons["routineDefaults"])
        for _ in sets..<4 {
            tap(app.steppers["routineSetCount"].buttons.element(boundBy: 0))
        }
        tap(app.navigationBars[spanish ? "Series y descansos" : "Sets and rest"].buttons["BackButton"])
    }

    func openSetSettings(in app: XCUIApplication, spanish: Bool) {
        let link = button(spanish ? "Series y descansos" : "Sets and rest", in: app)
        for _ in 0..<5 where !link.isHittable { app.swipeUp() }
        tap(link)
    }

    func allowWorkoutAccessIfRequested(_ app: XCUIApplication) {
        let workouts = app.switches["UIA.Health.Write.Workouts.SwitchCell.Switch"]
        if workouts.waitForExistence(timeout: 5) {
            if workouts.value as? String == "0" { workouts.tap() }
            tap(app.buttons["UIA.Health.Allow.Button"])
            XCTAssertTrue(workouts.waitForNonExistence(timeout: 8))
        }
    }

    func launch(_ app: XCUIApplication, spanish: Bool) {
        app.launchArguments = [
            "-AppleLanguages", spanish ? "(es)" : "(en)", "-AppleLocale", spanish ? "es_CR" : "en_US",
        ]
        app.launch()
    }

    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists || element.waitForExistence(timeout: 8), file: file, line: line)
        element.tap()
    }

    func button(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", title, title + ","))
            .firstMatch
    }

    func enter(_ text: String, in field: XCUIElement, replacing existing: String = "") {
        tap(field)
        if !existing.isEmpty {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        field.typeText(text + "\n")
    }
}
