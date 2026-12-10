import XCTest

@MainActor
final class GymSettingsUITests: WorkoutUITestCase {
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
}
