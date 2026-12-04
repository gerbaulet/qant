//
//  QuantUITests.swift
//  QuantUITests
//
//  Created by Clemens Gerbaulet on 23.08.26.
//

import XCTest

final class QuantUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func scrollToSeededMeal(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        let meal = app.staticTexts["Chicken Curry mit Reis"]

        XCTAssertTrue(
            app.buttons["today.addFood"].waitForExistence(timeout: 3),
            file: file,
            line: line
        )
        for _ in 0..<8 where !meal.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(meal.waitForExistence(timeout: 2), file: file, line: line)
        XCTAssertTrue(meal.isHittable, file: file, line: line)

        return meal
    }

    @MainActor
    private func scrollToFirstMealButton(
        in app: XCUIApplication,
        file: StaticString = #filePath,
        line: UInt = #line
    ) -> XCUIElement {
        let mealButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "meal.open."))
            .firstMatch

        XCTAssertTrue(
            app.buttons["today.addFood"].waitForExistence(timeout: 3),
            file: file,
            line: line
        )
        for _ in 0..<8 where !mealButton.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(mealButton.waitForExistence(timeout: 2), file: file, line: line)
        XCTAssertTrue(mealButton.isHittable, file: file, line: line)

        return mealButton
    }

    @MainActor
    func testAddFoodButtonUsesCompactTrailingLayout() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let button = app.buttons["today.addFood"]
        XCTAssertTrue(button.waitForExistence(timeout: 3))
        XCTAssertEqual(button.label, "Essen hinzufügen")
        XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        XCTAssertLessThan(button.frame.width, app.frame.width * 0.6)
        XCTAssertGreaterThan(button.frame.midX, app.frame.midX)
    }

    @MainActor
    func testShowsEnergyBalanceTableWithoutIntakeOrExpenditure() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let energyBalance = app.descendants(matching: .any)["today.energyBalance"]
        XCTAssertTrue(energyBalance.waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Energiebilanz am Tagesende"].exists)
        XCTAssertFalse(app.staticTexts["Voraussichtlich zum Tagesende"].exists)
        XCTAssertTrue(app.staticTexts["Aufnahme"].exists)
        XCTAssertTrue(app.staticTexts["Verbrauch"].exists)
        XCTAssertTrue(app.staticTexts["Tagesende"].exists)
        XCTAssertFalse(app.staticTexts["ZWISCHENSTAND"].exists)
        let intakeGoal = app.staticTexts["Aufnahmeziel"]
        let intakeGoalProgress = app.progressIndicators["Fortschritt zum Aufnahmeziel"]
        let protein = app.descendants(matching: .any)["today.nutrient.protein"]
        let carbohydrates = app.descendants(matching: .any)["today.nutrient.carbohydrates"]
        let fat = app.descendants(matching: .any)["today.nutrient.fat"]
        let fiber = app.descendants(matching: .any)["today.nutrient.fiber"]
        XCTAssertTrue(intakeGoal.waitForExistence(timeout: 2))
        XCTAssertTrue(intakeGoalProgress.exists)
        XCTAssertTrue(protein.waitForExistence(timeout: 2))
        XCTAssertTrue(carbohydrates.exists)
        XCTAssertTrue(fat.exists)
        XCTAssertTrue(fiber.exists)
        XCTAssertGreaterThan(protein.frame.minY, intakeGoal.frame.maxY)
        XCTAssertLessThan(protein.frame.minY - intakeGoal.frame.maxY, 100)
        XCTAssertLessThan(protein.frame.minY - intakeGoalProgress.frame.maxY, 18)
        XCTAssertGreaterThan(carbohydrates.frame.minY, protein.frame.maxY)
        XCTAssertGreaterThan(fat.frame.minY, carbohydrates.frame.maxY)
        XCTAssertGreaterThan(fiber.frame.minY, fat.frame.maxY)
        XCTAssertEqual(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@", "Ruhe "))
                .count,
            0
        )
        XCTAssertEqual(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@", "Aktiv "))
                .count,
            0
        )
    }

    @MainActor
    func testCapturesMealLocally() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let addFoodButton = app.buttons["today.addFood"]
        XCTAssertTrue(addFoodButton.waitForExistence(timeout: 3))
        addFoodButton.tap()

        let captureNavigationBar = app.navigationBars["Neue Mahlzeit"]
        XCTAssertTrue(captureNavigationBar.waitForExistence(timeout: 2))
        let cameraUnavailableAlert = app.alerts["Kamera nicht verfügbar"]
        XCTAssertTrue(cameraUnavailableAlert.waitForExistence(timeout: 2))
        cameraUnavailableAlert.buttons["OK"].tap()
        XCTAssertEqual(app.descendants(matching: .any)["meal.captureForm"].value as? String, "Kamera")
        XCTAssertTrue(app.buttons["meal.photoLibrary"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["meal.camera"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["meal.detailsDisclosure"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["meal.timestamp"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["meal.categoryDisclosure"].exists)
        XCTAssertFalse(app.staticTexts["Art der Mahlzeit"].exists)
        XCTAssertEqual(app.buttons["meal.save"].label, "Speichern")
        XCTAssertFalse(app.buttons["meal.saveForLater"].exists)

        let captureScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        captureScreenshot.name = "Meal capture"
        captureScreenshot.lifetime = .keepAlways
        add(captureScreenshot)

        let commentField = app.textFields["meal.comment"]
        XCTAssertTrue(commentField.waitForExistence(timeout: 2))
        app.swipeUp()
        commentField.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 2))
        XCTAssertLessThanOrEqual(commentField.frame.maxY, keyboard.frame.minY)
        commentField.typeText("UI-Test Mahlzeit")

        app.buttons["meal.save"].tap()
        XCTAssertTrue(captureNavigationBar.waitForNonExistence(timeout: 2))

        app.swipeUp()
        let savedMealState = app.staticTexts
            .matching(NSPredicate(
                format: "label IN %@",
                ["Ausstehend", "Wird analysiert", "Fehlgeschlagen", "Rückfrage"]
            ))
            .firstMatch
        XCTAssertTrue(savedMealState.waitForExistence(timeout: 2))

        let retryButton = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "meal.retry."))
            .firstMatch
        XCTAssertTrue(retryButton.waitForExistence(timeout: 2))

        let savedMealScreenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        savedMealScreenshot.name = "Saved meal analysis failure and retry"
        savedMealScreenshot.lifetime = .keepAlways
        add(savedMealScreenshot)
    }

    @MainActor
    func testConfirmsInteractiveDismissForUnsavedMealCapture() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let addFoodButton = app.buttons["today.addFood"]
        XCTAssertTrue(addFoodButton.waitForExistence(timeout: 3))
        addFoodButton.tap()

        let captureNavigationBar = app.navigationBars["Neue Mahlzeit"]
        XCTAssertTrue(captureNavigationBar.waitForExistence(timeout: 2))
        let cameraUnavailableAlert = app.alerts["Kamera nicht verfügbar"]
        XCTAssertTrue(cameraUnavailableAlert.waitForExistence(timeout: 2))
        cameraUnavailableAlert.buttons["OK"].tap()
        let commentField = app.textFields["meal.comment"]
        for _ in 0..<3 where !commentField.isHittable { app.swipeUp() }
        XCTAssertTrue(commentField.isHittable)
        commentField.tap()
        commentField.typeText("Nicht gespeicherte Mahlzeit")
        app.buttons["Fertig"].tap()

        let discardButton = app.buttons["Verwerfen"]
        let dismissHandle = app.descendants(matching: .any)["meal.dismissHandle"]
        XCTAssertTrue(dismissHandle.waitForExistence(timeout: 2))
        let sheetHandle = dismissHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let dismissTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
        sheetHandle.press(forDuration: 0.1, thenDragTo: dismissTarget)
        XCTAssertTrue(discardButton.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Änderungen verwerfen?"].exists)

        app.buttons["Weiter bearbeiten"].tap()
        XCTAssertTrue(captureNavigationBar.exists)
        app.buttons["Abbrechen"].tap()
        XCTAssertTrue(discardButton.waitForExistence(timeout: 2))
        discardButton.tap()
        XCTAssertTrue(captureNavigationBar.waitForNonExistence(timeout: 2))
    }

    @MainActor
    func testInsightsCombinesBalanceAndNutrientsOnOnePage() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let trendsTab = app.tabBars.buttons["Auswertung"]
        XCTAssertTrue(trendsTab.waitForExistence(timeout: 3))
        trendsTab.tap()

        XCTAssertTrue(app.navigationBars["Auswertung"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["insights.range"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["30 Tage"].exists)
        XCTAssertTrue(app.buttons["3 Monate"].exists)
        XCTAssertTrue(app.buttons["12 Monate"].exists)
        XCTAssertFalse(app.buttons["7 Tage"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["balance.setupHealth"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["trends.comparisonCard"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["insights.section"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["balance.model"].exists)
    }

    @MainActor
    func testQuickCaptureLaunchesDirectlyIntoCapture() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: ["--ui-testing", "--ui-testing-quick-capture"])
        app.launch()

        XCTAssertTrue(app.navigationBars["Schnellaufnahme"].waitForExistence(timeout: 3))
        XCTAssertFalse(app.textFields["meal.comment"].exists)
        XCTAssertFalse(app.buttons["meal.save"].exists)
        XCTAssertEqual(app.descendants(matching: .any)["meal.captureForm"].value as? String, "Kamera")

        if app.alerts.buttons["OK"].waitForExistence(timeout: 1) {
            app.alerts.buttons["OK"].tap()
        }

        app.buttons["Abbrechen"].tap()
        XCTAssertTrue(app.buttons["today.addFood"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testAppleHealthSettingsRowsUseCompactHeight() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let settingsButton = app.buttons["settings.open"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        let energyStatus = app.descendants(matching: .any)["settings.healthEnergyStatus"]
        let energyAccess = app.buttons["settings.healthEnergyAccess"]
        let weightStatus = app.descendants(matching: .any)["settings.healthWeightStatus"]
        let weightAccess = app.buttons["settings.healthWeightAccess"]

        XCTAssertTrue(energyStatus.waitForExistence(timeout: 2))
        XCTAssertTrue(energyAccess.waitForExistence(timeout: 2))
        let energyRowGap = energyAccess.frame.minY - energyStatus.frame.maxY
        XCTAssertLessThan(energyStatus.frame.height, 100)
        XCTAssertGreaterThan(energyRowGap, -1)
        XCTAssertLessThan(energyRowGap, 40)

        XCTAssertTrue(weightStatus.waitForExistence(timeout: 2))
        XCTAssertTrue(weightAccess.waitForExistence(timeout: 2))
        let weightRowGap = weightAccess.frame.minY - weightStatus.frame.maxY
        XCTAssertLessThan(weightStatus.frame.height, 100)
        XCTAssertGreaterThan(weightRowGap, -1)
        XCTAssertLessThan(weightRowGap, 40)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Compact Apple Health settings"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testPresentsSecureOpenRouterSettings() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let settingsButton = app.buttons["settings.open"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        XCTAssertTrue(app.navigationBars["Einstellungen"].waitForExistence(timeout: 2))
        XCTAssertTrue(
            app.buttons["settings.restingEnergyDiagnostics"].waitForExistence(timeout: 2)
        )
        let forecastToggle = app.descendants(matching: .any)["settings.mealAwareIntakeForecast"]
        for _ in 0..<4 where !forecastToggle.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(forecastToggle.waitForExistence(timeout: 2))
        let reminderButton = app.buttons["settings.createWeeklySummaryTestReminder"]
        for _ in 0..<4 where !reminderButton.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(reminderButton.waitForExistence(timeout: 2))

        let serverURLField = app.textFields["settings.quantServerURL"]
        for _ in 0..<4 where !serverURLField.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(serverURLField.waitForExistence(timeout: 2))

        let apiKeyField = app.secureTextFields["settings.openRouterAPIKey"]
        for _ in 0..<4 where !apiKeyField.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(apiKeyField.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["settings.openRouterModelPicker"].waitForExistence(timeout: 2))
        let advancedModelOptions = app.buttons["settings.openRouterAdvancedModelOptions"]
        for _ in 0..<3 where !advancedModelOptions.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(advancedModelOptions.isHittable)
        advancedModelOptions.tap()
        let manualModelField = app.textFields["settings.openRouterManualModelIdentifier"]
        for _ in 0..<3 where !manualModelField.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(manualModelField.waitForExistence(timeout: 2))
        let providerPicker = app.buttons["settings.openRouterProviderPreference"]
        for _ in 0..<3 where !providerPicker.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(providerPicker.waitForExistence(timeout: 2))
        let loadModelsButton = app.buttons["settings.loadOpenRouterModels"]
        for _ in 0..<3 where !loadModelsButton.exists {
            app.swipeUp()
        }
        XCTAssertTrue(loadModelsButton.waitForExistence(timeout: 2))
        let testConnectionButton = app.buttons["settings.testOpenRouter"]
        for _ in 0..<3 where !testConnectionButton.exists {
            app.swipeUp()
        }
        XCTAssertTrue(testConnectionButton.waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["Konfiguration speichern"].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "OpenRouter settings"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testPresentsIntakeForecastComparisonFromSettings() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let settingsButton = app.buttons["settings.open"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        let comparisonButton = app.buttons["settings.intakeForecastComparison"]
        for _ in 0..<5 where !comparisonButton.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(comparisonButton.waitForExistence(timeout: 2))
        XCTAssertTrue(comparisonButton.isHittable)
        comparisonButton.tap()

        XCTAssertTrue(app.navigationBars["Aufnahmeprognose"].waitForExistence(timeout: 2))
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.intakeForecastComparison.screen"]
                .waitForExistence(timeout: 2)
        )
        XCTAssertTrue(
            app.descendants(matching: .any)["settings.intakeForecastComparison.unavailable"]
                .waitForExistence(timeout: 2)
        )
        XCTAssertFalse(app.staticTexts["Experimentell"].exists)
    }

    @MainActor
    func testOpensMealPhotoViewer() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-photo",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForExistence(timeout: 2))

        let photo = app.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "meal.photo."))
            .firstMatch
        let detailTitle = app.staticTexts["meal.title"]
        XCTAssertTrue(photo.waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Fotos"].exists)
        XCTAssertTrue(detailTitle.waitForExistence(timeout: 2))
        XCTAssertTrue(photo.isHittable)
        XCTAssertLessThan(photo.frame.maxY, detailTitle.frame.minY)
        photo.tap()

        let photoViewer = app.descendants(matching: .any)["meal.photoViewer"]
        XCTAssertTrue(photoViewer.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["meal.closePhotoViewer"].exists)
        photoViewer.swipeDown()
        XCTAssertTrue(photoViewer.waitForNonExistence(timeout: 2))

        let reviewScroll = app.scrollViews["meal.reviewScroll"]
        XCTAssertTrue(reviewScroll.waitForExistence(timeout: 2))
        reviewScroll.swipeDown()
        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForNonExistence(timeout: 2))
    }

    @MainActor
    func testOpenRouterLogFinishesLoadingAndKeepsTabsResponsive() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launchArguments.append("--ui-testing-openrouter-log-entry")
        app.launch()

        let settingsButton = app.buttons["settings.open"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        let logLink = app.buttons["settings.openRouterTrafficLog"]
        for _ in 0..<8 where !logLink.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(logLink.waitForExistence(timeout: 2))
        logLink.tap()

        XCTAssertTrue(app.navigationBars["OpenRouter-Log"].waitForExistence(timeout: 2))
        let closeButton = app.buttons["settings.closeOpenRouterTrafficLog"]
        XCTAssertTrue(closeButton.waitForExistence(timeout: 2))
        let entry = app.buttons["settings.openRouterTrafficLogEntry.AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE"]
        XCTAssertTrue(entry.waitForExistence(timeout: 3))
        entry.tap()

        XCTAssertTrue(app.navigationBars["Request-Details"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Request"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Response"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Bitte analysieren'")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Testantwort'")).firstMatch.exists)

        for _ in 0..<6 {
            app.swipeUp()
        }

        let backButton = app.navigationBars["Request-Details"].buttons["OpenRouter-Log"]
        XCTAssertTrue(backButton.waitForExistence(timeout: 2))
        backButton.tap()
        XCTAssertTrue(closeButton.waitForExistence(timeout: 2))
        closeButton.tap()
        XCTAssertTrue(app.navigationBars["Einstellungen"].waitForExistence(timeout: 2))

        app.buttons["settings.close"].tap()
        let todayTab = app.tabBars.buttons["Heute"]
        XCTAssertTrue(todayTab.isHittable)
        todayTab.tap()
        XCTAssertTrue(app.buttons["today.addFood"].waitForExistence(timeout: 2))
    }

    func testStorageSectionUsesCompactHeight() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let settingsButton = app.buttons["settings.open"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 3))
        settingsButton.tap()

        let storageSection = app.otherElements["settings.storageSection"]
        for _ in 0..<5 where !storageSection.isHittable {
            app.swipeUp()
        }

        XCTAssertTrue(storageSection.waitForExistence(timeout: 2))
        XCTAssertLessThan(storageSection.frame.height, app.frame.height * 0.5)
    }

    @MainActor
    func testMealsTitleStaysAboveGroupingControl() throws {
        let app = XCUIApplication()
        app.launchArguments.append("--ui-testing")
        app.launch()

        let mealsTab = app.tabBars.buttons["Mahlzeiten"]
        XCTAssertTrue(mealsTab.waitForExistence(timeout: 3))
        mealsTab.tap()

        let navigationBar = app.navigationBars["Mahlzeiten"]
        let daySegment = app.buttons["Tag"]
        XCTAssertTrue(navigationBar.waitForExistence(timeout: 2))
        XCTAssertTrue(daySegment.waitForExistence(timeout: 2))
        XCTAssertLessThanOrEqual(navigationBar.frame.maxY, daySegment.frame.minY)
    }

    @MainActor
    func testTodayKeepsScrollPositionAcrossTabSwitches() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        let positionBeforeSwitch = mealName.frame.midY

        let mealsTab = app.tabBars.buttons["Mahlzeiten"]
        XCTAssertTrue(mealsTab.isHittable)
        mealsTab.tap()
        XCTAssertTrue(app.navigationBars["Mahlzeiten"].waitForExistence(timeout: 2))

        let todayTab = app.tabBars.buttons["Heute"]
        XCTAssertTrue(todayTab.isHittable)
        todayTab.tap()
        XCTAssertTrue(mealName.waitForExistence(timeout: 2))
        XCTAssertTrue(mealName.isHittable)
        XCTAssertEqual(mealName.frame.midY, positionBeforeSwitch, accuracy: 20)
    }

    @MainActor
    func testSearchesMealsByCurrentAnalysisContent() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmed",
        ])
        app.launch()

        let mealsTab = app.tabBars.buttons["Mahlzeiten"]
        XCTAssertTrue(mealsTab.waitForExistence(timeout: 3))
        mealsTab.tap()

        let searchField = app.searchFields["Mahlzeiten durchsuchen"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 2))
        searchField.tap()
        searchField.typeText("Reis")
        XCTAssertTrue(app.staticTexts["Chicken Curry mit Reis"].waitForExistence(timeout: 2))

        let clearSearch = searchField.buttons
            .matching(NSPredicate(format: "label IN %@", ["Clear text", "Text löschen"]))
            .firstMatch
        XCTAssertTrue(clearSearch.waitForExistence(timeout: 2))
        clearSearch.tap()
        searchField.typeText("Kartoffelsalat")
        XCTAssertTrue(app.staticTexts["Keine Mahlzeiten gefunden"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Versuche einen anderen Suchbegriff."].exists)
    }

    @MainActor
    func testHidesLiveAnalysisDetails() throws {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--ui-testing-review-progress"]
        app.launch()
        XCTAssertFalse(app.buttons["analysis.activity"].waitForExistence(timeout: 1))
        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()
        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.descendants(matching: .any)["meal.status.analyzing"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Laufende Analyse"].exists)
        XCTAssertFalse(app.staticTexts["meal.analysisProgress.counts"].exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "JSON wird empfangen")).firstMatch.exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "estimatedTotalWeightGrams")).firstMatch.exists)
    }

    @MainActor
    func testSwitchesTabsWhileMealIsAnalyzing() throws {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--ui-testing-review-progress"]
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()
        XCTAssertTrue(app.descendants(matching: .any)["meal.status.analyzing"].waitForExistence(timeout: 3))

        let trendsTab = app.tabBars.buttons["Auswertung"]
        XCTAssertTrue(trendsTab.waitForExistence(timeout: 2))
        trendsTab.tap()
        XCTAssertTrue(app.navigationBars["Auswertung"].waitForExistence(timeout: 2))

        let todayTab = app.tabBars.buttons["Heute"]
        XCTAssertTrue(todayTab.waitForExistence(timeout: 2))
        todayTab.tap()
        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["meal.status.analyzing"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Laufende Analyse"].exists)
    }

    @MainActor
    func testReviewsAutomaticallyConfirmedNutritionEstimate() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.tabBars.buttons["Heute"].exists)
        XCTAssertTrue(app.staticTexts["~785 kcal"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Bestätigt"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["meal.confirm"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["meal.actionBar"].exists)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Nutrition analysis review"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testShowsFiberOnTodayAndMealDetails() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let dailyFiber = app.descendants(matching: .any)["today.nutrient.fiber"]
        XCTAssertTrue(dailyFiber.waitForExistence(timeout: 3))

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let mealFiber = app.descendants(matching: .any)["meal.nutrient.fiber"]
        XCTAssertTrue(mealFiber.waitForExistence(timeout: 2))
    }

    @MainActor
    func testShowsAdditionalNutrientsInMealSummaryWithoutDisclosure() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let sugar = app.descendants(matching: .any)["meal.nutrient.sugar"]
        let saturatedFat = app.descendants(matching: .any)["meal.nutrient.saturatedFat"]
        let sodium = app.descendants(matching: .any)["meal.nutrient.sodium"]
        for _ in 0..<4 where !sugar.exists {
            app.swipeUp()
        }
        XCTAssertTrue(sugar.waitForExistence(timeout: 2))
        XCTAssertTrue(saturatedFat.exists)
        XCTAssertTrue(sodium.exists)
        XCTAssertFalse(app.buttons["Weitere Nährwerte"].exists)

        let components = app.staticTexts["Bestandteile"]
        for _ in 0..<4 where !components.exists {
            app.swipeUp()
        }
        XCTAssertTrue(components.waitForExistence(timeout: 2))
        XCTAssertLessThan(sugar.frame.minY, components.frame.minY)
        XCTAssertLessThan(saturatedFat.frame.minY, components.frame.minY)
        XCTAssertLessThan(sodium.frame.minY, components.frame.minY)
    }

    @MainActor
    func testShowsEachAnalysisCallCostAndTheirTotal() throws {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--ui-testing-review-costs"]
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let analysisHistory = app.buttons["Analyseverlauf"]
        for _ in 0..<10 where !analysisHistory.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(analysisHistory.waitForExistence(timeout: 2))
        analysisHistory.tap()

        let costSummary = app.descendants(matching: .any)["meal.analysis.costSummary"]
        for _ in 0..<5 where !costSummary.exists {
            app.swipeUp()
        }
        XCTAssertTrue(costSummary.waitForExistence(timeout: 2))
        XCTAssertTrue(costSummary.label.contains("Gesamtkosten"))
        XCTAssertTrue(costSummary.label.contains("0,0035 USD"))

        let firstCallCost = app.staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@", "0,002 USD"))
            .firstMatch
        for _ in 0..<5 where !firstCallCost.exists {
            app.swipeUp()
        }
        XCTAssertTrue(firstCallCost.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Fehler: Nährwerte sind widersprüchlich."].exists)

        let secondCallCost = app.staticTexts
            .matching(NSPredicate(format: "label CONTAINS %@", "0,0015 USD"))
            .firstMatch
        for _ in 0..<5 where !secondCallCost.exists {
            app.swipeUp()
        }
        XCTAssertTrue(secondCallCost.waitForExistence(timeout: 2))
    }

    @MainActor
    func testShowsNutritionValuesForEachMealComponent() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let rice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reis,")).firstMatch
        for _ in 0..<4 where !rice.isHittable || rice.frame.maxY > app.frame.height * 0.65 {
            app.swipeUp()
        }
        XCTAssertTrue(app.staticTexts["Bestandteile"].waitForExistence(timeout: 2))
        XCTAssertTrue(rice.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["~160 g"].exists)
        XCTAssertFalse(app.sliders["meal.componentMultiplier.1"].exists)
        rice.tap()
        XCTAssertTrue(app.sliders["meal.componentMultiplier.1"].waitForExistence(timeout: 2))

        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "~285 kcal")).firstMatch.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "~6,0 g")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "~72 g")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "~0,0 g")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "~5,0 g")).firstMatch.exists)
    }

    @MainActor
    func testPersistsIndividualComponentPortion() throws {
        let app = XCUIApplication()
        app.launchArguments += ["--ui-testing", "--ui-testing-review-confirmation"]
        app.launch()
        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()
        let rice = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reis,")).firstMatch
        for _ in 0..<4 where !rice.isHittable || rice.frame.maxY > app.frame.height * 0.65 { app.swipeUp() }
        rice.tap()
        let slider = app.sliders["meal.componentMultiplier.1"]
        for _ in 0..<3 where !slider.isHittable || slider.frame.maxY > app.frame.height * 0.65 { app.swipeUp() }
        XCTAssertTrue(slider.waitForExistence(timeout: 2))
        slider.adjust(toNormalizedSliderPosition: 0.5)
        let adjustedValue = try XCTUnwrap(slider.value as? String)
        let multiplier = try XCTUnwrap(Double(adjustedValue.replacingOccurrences(of: "-fach", with: "").replacingOccurrences(of: ",", with: ".")))
        XCTAssertGreaterThan(multiplier, 1)
        let energy = "~\(Int((285 * multiplier).rounded())) kcal"
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", energy)).firstMatch.exists)
        XCTAssertTrue(app.staticTexts["~280 g"].exists)
        app.navigationBars["Mahlzeit"].buttons["Heute"].tap()
        scrollToSeededMeal(in: app).tap()
        for _ in 0..<4 where !rice.isHittable || rice.frame.maxY > app.frame.height * 0.65 { app.swipeUp() }
        rice.tap()
        XCTAssertTrue(slider.waitForExistence(timeout: 2))
        XCTAssertEqual(slider.value as? String, adjustedValue)
        XCTAssertTrue(app.staticTexts["~\(Int((160 * multiplier).rounded())) g"].exists)
    }

    @MainActor
    func testPersistsAdjustedPortionAfterSliderInteraction() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let slider = app.sliders["meal.portionMultiplier"]
        XCTAssertTrue(slider.waitForExistence(timeout: 2))
        slider.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertTrue((slider.value as? String)?.contains("2") == true)

        app.navigationBars["Mahlzeit"].buttons["Heute"].tap()
        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForNonExistence(timeout: 2))
        scrollToSeededMeal(in: app).tap()

        let reopenedSlider = app.sliders["meal.portionMultiplier"]
        XCTAssertTrue(reopenedSlider.waitForExistence(timeout: 2))
        XCTAssertTrue((reopenedSlider.value as? String)?.contains("2") == true)
    }

    @MainActor
    func testDeletesMealFromReview() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        XCTAssertTrue(app.buttons["meal.actions"].waitForExistence(timeout: 2))
        app.buttons["meal.actions"].tap()
        XCTAssertTrue(app.buttons["meal.delete"].waitForExistence(timeout: 2))
        app.buttons["meal.delete"].tap()
        XCTAssertTrue(app.buttons["Mahlzeit löschen"].waitForExistence(timeout: 2))
        app.buttons["Mahlzeit löschen"].tap()

        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForNonExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["Chicken Curry mit Reis"].exists)
    }

    @MainActor
    func testDuplicatesConfirmedMealFromReview() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmed",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        XCTAssertTrue(app.buttons["meal.actions"].waitForExistence(timeout: 2))
        app.buttons["meal.actions"].tap()
        let duplicateButton = app.buttons["meal.duplicate"]
        XCTAssertTrue(duplicateButton.waitForExistence(timeout: 2))
        duplicateButton.tap()

        XCTAssertTrue(app.navigationBars["Mahlzeit"].exists)

        app.navigationBars["Mahlzeit"].buttons["Heute"].tap()
        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForNonExistence(timeout: 2))
        XCTAssertEqual(
            app.staticTexts.matching(NSPredicate(format: "label == %@", "Chicken Curry mit Reis")).count,
            2
        )
    }

    @MainActor
    func testQuickCaptureDismissesMealReviewAndOpensCamera() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-confirmation",
            "--ui-testing-quick-capture-from-review",
        ])
        app.launch()

        let mealButton = scrollToFirstMealButton(in: app)
        mealButton.tap()

        let captureForm = app.descendants(matching: .any)["meal.captureForm"]
        XCTAssertTrue(captureForm.waitForExistence(timeout: 4))
        XCTAssertEqual(captureForm.value as? String, "Kamera")
        XCTAssertFalse(app.navigationBars["Mahlzeit"].exists)
    }

    @MainActor
    func testPresentsClarificationChoices() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-clarification",
        ])
        app.launch()

        let mealName = scrollToSeededMeal(in: app)
        mealName.tap()

        let answerField = app.textFields["meal.clarificationAnswer"]
        let submitButton = app.buttons["meal.submitClarification"]
        XCTAssertTrue(answerField.waitForExistence(timeout: 2))
        XCTAssertTrue(app.buttons["meal.bestEstimate"].waitForExistence(timeout: 2))
        XCTAssertTrue(app.descendants(matching: .any)["meal.actionBar"].exists)
        XCTAssertFalse(submitButton.isEnabled)

        answerField.tap()
        answerField.typeText("Etwa 250 Gramm")
        XCTAssertTrue(answerField.isHittable)
        XCTAssertTrue(submitButton.isHittable)
        XCTAssertLessThanOrEqual(answerField.frame.maxY, submitButton.frame.minY)

        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Nutrition clarification"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor
    func testShowsAnalysisFailureReasonInMealDetails() throws {
        let app = XCUIApplication()
        app.launchArguments.append(contentsOf: [
            "--ui-testing",
            "--ui-testing-review-failure",
        ])
        app.launch()

        let mealButton = scrollToFirstMealButton(in: app)
        mealButton.tap()

        XCTAssertTrue(app.navigationBars["Mahlzeit"].waitForExistence(timeout: 2))
        let reason = app.descendants(matching: .any)["meal.analysisFailureReason"]
        XCTAssertTrue(reason.waitForExistence(timeout: 2))
        XCTAssertTrue(app.staticTexts["Grund des Fehlers"].exists)
        XCTAssertTrue(app.staticTexts["OpenRouter-Fehler 400: Kein Anbieter unterstützt strukturierte Ausgaben."].exists)
    }

}

private extension XCUIElement {
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let predicate = NSPredicate(format: "exists == false")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
    }
}
