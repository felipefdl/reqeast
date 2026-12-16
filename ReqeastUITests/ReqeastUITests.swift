//
//  ReqeastUITests.swift
//  ReqeastUITests
//

import XCTest

nonisolated final class ReqeastUITests: XCTestCase {
    @MainActor var app: XCUIApplication!

    @MainActor override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-screenshotMode"]
        app.launch()
        UITestHelpers.waitForDemoData(in: app)
    }

    // MARK: - ProjectManagerView Tests

    @MainActor func testSidebarShowsProjects() throws {
        let projectNames = ["Weather API", "Stripe Payments", "Chat Platform", "IoT Gateway"]
        for name in projectNames {
            let row = UITestHelpers.projectRow(named: name, in: app)
            XCTAssertTrue(row.waitForExistence(timeout: 5), "Project '\(name)' should exist in sidebar")
        }
    }

    @MainActor func testSelectProjectShowsRequests() throws {
        let projectRow = UITestHelpers.projectRow(named: "Weather API", in: app)
        XCTAssertTrue(projectRow.waitForExistence(timeout: 5))
        UITestHelpers.press(projectRow)
        Thread.sleep(forTimeInterval: 0.5)

        let requestRow = UITestHelpers.requestRow(named: "GET Current Weather", in: app)
        XCTAssertTrue(requestRow.waitForExistence(timeout: 5), "Request row should appear after selecting project")
    }

    @MainActor func testSelectRequestShowsEditor() throws {
        let projectRow = UITestHelpers.projectRow(named: "Weather API", in: app)
        XCTAssertTrue(projectRow.waitForExistence(timeout: 5))
        UITestHelpers.press(projectRow)
        Thread.sleep(forTimeInterval: 0.5)

        let requestRow = UITestHelpers.requestRow(named: "GET Current Weather", in: app)
        XCTAssertTrue(requestRow.waitForExistence(timeout: 5))
        UITestHelpers.press(requestRow)
        Thread.sleep(forTimeInterval: 0.5)

        // The URL bar or editor area should exist
        let editor = app.textFields.firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "Editor should appear after selecting request")
    }

    @MainActor func testProjectSwitching() throws {
        // Select Weather API project
        let weatherRow = UITestHelpers.projectRow(named: "Weather API", in: app)
        XCTAssertTrue(weatherRow.waitForExistence(timeout: 5))
        UITestHelpers.press(weatherRow)
        Thread.sleep(forTimeInterval: 0.5)

        let weatherRequest = app.staticTexts["request-GET Current Weather"].firstMatch
        XCTAssertTrue(weatherRequest.waitForExistence(timeout: 5), "Weather request should appear")

        // Navigate back to project list via the Projects button in the sidebar toolbar
        let backButton = app.buttons["Projects"].firstMatch
        XCTAssertTrue(backButton.waitForExistence(timeout: 5), "Projects back button should exist in sidebar")
        UITestHelpers.press(backButton)
        Thread.sleep(forTimeInterval: 0.5)

        // Select a different project
        let iotRow = UITestHelpers.projectRow(named: "IoT Gateway", in: app)
        XCTAssertTrue(iotRow.waitForExistence(timeout: 5), "IoT Gateway project should appear after navigating back")
        UITestHelpers.press(iotRow)
        Thread.sleep(forTimeInterval: 0.5)

        let tcpRequest = app.staticTexts["request-TCP Telemetry Stream"].firstMatch
        XCTAssertTrue(tcpRequest.waitForExistence(timeout: 5), "TCP request should appear for IoT project")
    }

    @MainActor func testCreateProjectSheet() throws {
        // The sidebar Add control is a menu; New Project opens the create sheet.
        let addButton = UITestHelpers.sidebarAddControl(in: app)
        XCTAssertTrue(addButton.waitForExistence(timeout: 5), "Add menu should exist")
        UITestHelpers.press(addButton)
        #if os(macOS)
        // Scope to the Add popup: File > New Project also matches app.menuItems["New Project"] but sits off screen.
        let newProject = addButton.menuItems["New Project"].firstMatch
        #else
        let newProject = app.buttons["New Project"].firstMatch
        #endif
        XCTAssertTrue(newProject.waitForExistence(timeout: 3), "New Project menu item should exist")
        UITestHelpers.press(newProject)

        let sheet = app.sheets.firstMatch
        let nameField = app.textFields.firstMatch
        let sheetOrField = sheet.waitForExistence(timeout: 3) || nameField.waitForExistence(timeout: 3)
        XCTAssertTrue(sheetOrField, "Create project sheet should appear")
    }

    // MARK: - HttpRequestView Tests

    @MainActor func testHttpRequestTabSwitching() throws {
        navigateToHttpRequest()

        // Look for tab buttons (Params, Headers, etc.)
        let headersTab = app.buttons["Headers"].firstMatch
        if headersTab.waitForExistence(timeout: 5) {
            UITestHelpers.press(headersTab)
            Thread.sleep(forTimeInterval: 0.3)
            XCTAssertTrue(headersTab.exists, "Headers tab should be visible after switching")
        }
    }

    @MainActor func testHttpResponseEmptyState() throws {
        navigateToHttpRequest()

        // Check for "No Response" empty state
        let noResponse = app.staticTexts["No Response"].firstMatch
        XCTAssertTrue(noResponse.waitForExistence(timeout: 5), "No Response empty state should appear")
    }

    @MainActor func testHttpMethodPicker() throws {
        navigateToHttpRequest()

        // The method picker should show GET for the demo request.
        // SwiftUI Picker renders differently per platform: check multiple element types.
        let found = app.staticTexts["GET"].firstMatch.waitForExistence(timeout: 5)
            || app.buttons["GET"].firstMatch.waitForExistence(timeout: 3)
            || app.menuButtons["GET"].firstMatch.waitForExistence(timeout: 3)
            || app.popUpButtons["GET"].firstMatch.waitForExistence(timeout: 3)
        XCTAssertTrue(found, "Method picker should show GET")
    }

    // MARK: - Helpers

    @MainActor private func navigateToHttpRequest() {
        let projectRow = UITestHelpers.projectRow(named: "Weather API", in: app)
        if projectRow.waitForExistence(timeout: 5) {
            UITestHelpers.press(projectRow)
            Thread.sleep(forTimeInterval: 0.5)
        }

        let requestRow = UITestHelpers.requestRow(named: "GET Current Weather", in: app)
        if requestRow.waitForExistence(timeout: 5) {
            UITestHelpers.press(requestRow)
            Thread.sleep(forTimeInterval: 0.5)
        }
    }
}
