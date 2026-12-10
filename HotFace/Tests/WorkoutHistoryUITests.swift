import XCTest

@MainActor
final class WorkoutHistoryUITests: WorkoutUITestCase {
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
}
