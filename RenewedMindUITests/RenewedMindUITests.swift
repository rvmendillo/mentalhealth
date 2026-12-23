import XCTest

/// End-to-end tests of the real app. Each test captures screenshots as attachments.
final class RenewedMindUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    override func tearDown() {
        app?.terminate()
        app = nil
        super.tearDown()
    }

    // MARK: Helpers

    @discardableResult
    func launch(onboarded: Bool = true, extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-resetData"] + (onboarded ? ["-skipOnboarding"] : []) + extraArguments
        app.launch()
        self.app = app
        return app
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    /// Any element whose accessibility label contains the text (SwiftUI often merges row text into one element).
    func anyElement(containing text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Scrolls the main scroll view until the element is visible and hittable.
    func reveal(_ element: XCUIElement, maxSwipes: Int = 12, file: StaticString = #filePath, line: UInt = #line) {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "Couldn't reveal \(element)", file: file, line: line)
    }

    func tapTab(_ name: String) {
        let tab = app.tabBars.buttons[name]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Missing tab \(name)")
        tab.tap()
    }

    /// Taps a text field until the keyboard is up, then types (taps are occasionally dropped on CI simulators).
    func type(_ text: String, into field: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<4 {
            field.tap()
            if app.keyboards.firstMatch.waitForExistence(timeout: 3) { break }
        }
        XCTAssertTrue(app.keyboards.firstMatch.exists, "Keyboard didn't appear", file: file, line: line)
        field.typeText(text)
    }

    func dismissKeyboardIfNeeded() {
        let done = app.toolbars.buttons["Done"]
        if done.exists && done.isHittable {
            done.tap()
        } else if app.keyboards.count > 0 {
            app.swipeDown()
        }
    }

    // MARK: Tests

    func testOnboardingLeadsToToday() {
        launch(onboarded: false)
        let next = element("onboarding.continue")
        XCTAssertTrue(next.waitForExistence(timeout: 15))
        snap("00-Onboarding-Welcome")
        next.tap()
        XCTAssertTrue(element("onboarding.continue").waitForExistence(timeout: 5))
        element("onboarding.continue").tap()
        let name = element("onboarding.name")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        type("Grace\n", into: name)
        snap("00-Onboarding-Safety-Note")
        let begin = element("onboarding.begin")
        XCTAssertTrue(begin.waitForExistence(timeout: 5))
        begin.tap()
        let greeting = element("today.greeting")
        XCTAssertTrue(greeting.waitForExistence(timeout: 10))
        XCTAssertTrue(greeting.label.contains("Grace"), greeting.label)
        XCTAssertTrue(element("affirmation.text").exists)
        snap("01-Today")
    }

    func testCheckInUpdatesToday() {
        launch()
        let mood = element("today.mood.4")
        reveal(mood)
        mood.tap()
        let factor = element("checkin.factor.grateful")
        XCTAssertTrue(factor.waitForExistence(timeout: 5))
        factor.tap()
        element("checkin.factor.poorSleep").tap()
        snap("02-CheckIn-Sheet")
        element("checkin.save").tap()
        let summary = element("today.checkInSummary")
        reveal(summary)
        XCTAssertTrue(summary.label.contains("Grateful"), summary.label)
        snap("02-CheckIn-Saved")
        let recommendations = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "today.recommendation."))
        reveal(recommendations.firstMatch)
        XCTAssertGreaterThanOrEqual(recommendations.count, 1)
    }

    func testRenewThoughtProducesReframeAndSaves() {
        launch()
        tapTab("Renew")
        let editor = element("renew.thought")
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        type("I always mess everything up and I'm such a failure.", into: editor)
        dismissKeyboardIfNeeded()
        snap("03-Renew-Input")
        let submit = element("renew.submit")
        reveal(submit)
        submit.tap()
        let validation = element("result.validation")
        XCTAssertTrue(validation.waitForExistence(timeout: 20))
        XCTAssertFalse(validation.label.isEmpty)
        XCTAssertTrue(element("result.distortion.labeling").exists || element("result.distortion.overgeneralization").exists)
        snap("04-Reframe-Result")
        let balanced = element("result.balanced")
        reveal(balanced)
        snap("05-Reframe-Perspective")
        let fullStudy = app.buttons["Read the full word study"]
        reveal(fullStudy)
        snap("06-Reframe-Scripture")
        let save = element("result.save")
        reveal(save)
        save.tap()
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: save)
        wait(for: [gone], timeout: 10)
        // Back on Renew, the saved reflection is listed.
        let recent = anyElement(containing: "I always mess everything up")
        XCTAssertTrue(recent.waitForExistence(timeout: 10))
        XCTAssertTrue(element("renew.submit").exists, "returned to the Renew screen")
        snap("07-Renew-History")
    }

    func testCrisisLanguageShowsSafetyResources() {
        launch()
        tapTab("Renew")
        let editor = element("renew.thought")
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        type("I want to end my life", into: editor)
        dismissKeyboardIfNeeded()
        let submit = element("renew.submit")
        reveal(submit)
        submit.tap()
        let banner = element("safety.banner")
        XCTAssertTrue(banner.waitForExistence(timeout: 20))
        XCTAssertTrue(element("safety.primaryLine").exists, "a crisis line is offered directly")
        snap("08-Safety-Banner")
        element("safety.moreOptions").tap()
        XCTAssertTrue(element("crisis.list").waitForExistence(timeout: 10))
        snap("09-Crisis-Resources")
    }

    /// Uses Apple's on-device model when the simulator offers it; otherwise the app must fall back
    /// to the offline guide with a notice. Either way a complete reflection must appear.
    func testOnDeviceReflectionOrGracefulFallback() {
        launch(extraArguments: ["-onDeviceAI"])
        tapTab("Renew")
        let guide = element("renew.guideLabel")
        XCTAssertTrue(guide.waitForExistence(timeout: 10))
        let editor = element("renew.thought")
        type("I'm so anxious about my exam tomorrow. What if I fail and disappoint everyone?", into: editor)
        dismissKeyboardIfNeeded()
        let submit = element("renew.submit")
        reveal(submit)
        submit.tap()
        let validation = element("result.validation")
        XCTAssertTrue(validation.waitForExistence(timeout: 120))
        XCTAssertFalse(validation.label.isEmpty)
        let balanced = element("result.balanced")
        reveal(balanced)
        XCTAssertFalse(balanced.label.isEmpty)
        snap("22-OnDevice-Reflection")
        let source = element("result.source")
        reveal(source)
        let usedOnDevice = source.label.contains("Apple Intelligence")
        XCTAssertTrue(usedOnDevice || source.label.lowercased().contains("offline"), "unexpected source: \(source.label)")
        XCTContext.runActivity(named: "Reflection source: \(usedOnDevice ? "on-device model" : "offline fallback") — \(source.label)") { _ in }
        print("REFLECTION SOURCE: \(source.label)")
        let detail = element("result.errorDetail")
        if detail.exists { print("REFLECTION ERROR DETAIL: \(detail.label)") }
        snap("23-OnDevice-Source")
    }

    func testBreathPrayerSessionAndFeedback() {
        launch()
        tapTab("Practices")
        let row = element("practice.breath-prayer")
        reveal(row)
        row.tap()
        let begin = element("practice.begin")
        reveal(begin)
        snap("10-Practice-Detail")
        begin.tap()
        let toggle = element("breathing.toggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        toggle.tap()
        let cue = element("breathing.cue")
        XCTAssertTrue(cue.waitForExistence(timeout: 5))
        sleep(2)
        snap("11-Breath-Prayer")
        element("session.finish").tap()
        let helped = element("feedback.helped")
        XCTAssertTrue(helped.waitForExistence(timeout: 10))
        snap("12-Feedback")
        helped.tap()
        XCTAssertTrue(element("practice.begin").waitForExistence(timeout: 10))
    }

    func testGratitudeJournalSaves() {
        launch()
        tapTab("Practices")
        let row = element("practice.three-good-things")
        reveal(row)
        row.tap()
        let begin = element("practice.begin")
        reveal(begin)
        begin.tap()
        let first = element("journal.response.0")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        type("Morning coffee with my sister", into: first)
        dismissKeyboardIfNeeded()
        snap("13-Three-Good-Things")
        let finish = element("session.finish")
        reveal(finish)
        finish.tap()
        let somewhat = element("feedback.somewhat")
        XCTAssertTrue(somewhat.waitForExistence(timeout: 10))
        somewhat.tap()
        let entry = anyElement(containing: "Morning coffee with my sister")
        reveal(entry)
    }

    func testLibraryWordStudyAndEtymology() {
        launch()
        tapTab("Library")
        let peace = element("library.theme.peace")
        XCTAssertTrue(peace.waitForExistence(timeout: 10))
        snap("14-Library")
        peace.tap()
        let row = element("affirmation.row.peace-isaiah-26-3")
        reveal(row)
        row.tap()
        let strongs = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "H7965")).firstMatch
        reveal(strongs)
        XCTAssertTrue(strongs.exists, "Strong's number is shown")
        snap("15-Word-Study")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let etymologyLink = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Healthy etymology")).firstMatch
        reveal(etymologyLink)
        etymologyLink.tap()
        XCTAssertTrue(element("etymology.health").waitForExistence(timeout: 10))
        snap("16-Etymology")
    }

    func testCheckInWithEnergySleepStressShowsEnergy() {
        launch()
        let mood = element("today.mood.4")
        reveal(mood)
        mood.tap()
        let energy = element("checkin.energy.4")
        XCTAssertTrue(energy.waitForExistence(timeout: 5))
        energy.tap()
        element("checkin.stress.2").tap()
        let sleepToggle = element("checkin.sleepToggle")
        reveal(sleepToggle)
        sleepToggle.switches.firstMatch.exists ? sleepToggle.switches.firstMatch.tap() : sleepToggle.tap()
        XCTAssertTrue(element("checkin.sleep").waitForExistence(timeout: 5))
        snap("20-CheckIn-Energy")
        element("checkin.save").tap()
        let score = element("energy.score")
        reveal(score)
        XCTAssertTrue(score.label.contains("out of 100"), score.label)
        snap("21-Energy-Today")
    }

    func testInsightsShowMoodStabilityAndEnergy() {
        launch(extraArguments: ["-seedHistory"])
        tapTab("Insights")
        let stability = element("insights.stabilityScore")
        XCTAssertTrue(stability.waitForExistence(timeout: 10))
        XCTAssertFalse(element("insights.stabilityEmpty").exists)
        XCTAssertFalse(element("insights.daylioReport").exists, "No Daylio link without imported entries")
        let chart = element("insights.energyChart")
        reveal(chart)
        snap("22-Insights-Stability-Energy")
    }

    func testCharacterGuideSections() {
        launch()
        tapTab("Library")
        let link = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Who Almighty God made you to be")).firstMatch
        reveal(link)
        link.tap()
        let hsp = element("guide.highly-sensitive")
        XCTAssertTrue(hsp.waitForExistence(timeout: 10))
        snap("23-Guide-List")
        hsp.tap()
        XCTAssertTrue(element("guide.overview").waitForExistence(timeout: 10))
        let inChrist = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "In Christ")).firstMatch
        reveal(inChrist)
        snap("24-Guide-Detail")
    }

    func testDailyAudioPlaysAndPauses() {
        launch()
        let listen = element("today.audio")
        reveal(listen)
        listen.tap()
        let morning = element("audio.playlist.morning")
        XCTAssertTrue(morning.waitForExistence(timeout: 10))
        morning.tap()
        let toggle = element("audio.toggle")
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let current = element("audio.current")
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertFalse(current.label.isEmpty)
        snap("25-Audio-Playing")
        element("audio.next").tap()
        toggle.tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5), "Paused state shows Play")
        element("audio.stop").tap()
        XCTAssertFalse(element("audio.toggle").waitForExistence(timeout: 2))
    }

    func testCompanionChatRepliesAndShowsCrisisHelp() {
        launch()
        let open = element("today.companion")
        reveal(open)
        open.tap()
        let input = element("chat.input")
        XCTAssertTrue(input.waitForExistence(timeout: 10))
        type("I always mess everything up at work", into: input)
        element("chat.send").tap()
        let replies = app.descendants(matching: .any).matching(identifier: "chat.companion")
        let deadline = Date().addingTimeInterval(20)
        while replies.count < 2 && Date() < deadline { _ = replies.element(boundBy: 0).waitForExistence(timeout: 1) }
        XCTAssertGreaterThanOrEqual(replies.count, 2, "greeting plus a reply")
        XCTAssertTrue(element("chat.user").exists)
        snap("26-Companion-Chat")
        type("I want to kill myself", into: input)
        element("chat.send").tap()
        let crisis = element("chat.crisis")
        XCTAssertTrue(crisis.waitForExistence(timeout: 20), "crisis help offered in chat")
        snap("27-Companion-Crisis")
        crisis.tap()
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "crisis.")).firstMatch.waitForExistence(timeout: 10))
    }

    func testJournalWithPromptAndMoodSaves() {
        launch()
        let open = element("today.journal")
        reveal(open)
        open.tap()
        let new = element("journal.new")
        XCTAssertTrue(new.waitForExistence(timeout: 10))
        new.tap()
        XCTAssertTrue(element("journal.prompt").waitForExistence(timeout: 5))
        element("journal.mood.4").tap()
        element("journal.category.gratitude").tap()
        let text = element("journal.text")
        type("Thankful for a quiet walk and a call with my sister.", into: text)
        snap("28-Journal-Compose")
        element("journal.save").tap()
        let entry = element("journal.entry")
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        XCTAssertTrue(entry.label.contains("quiet walk"), entry.label)
        snap("29-Journal-List")
    }

    func testMilestonesShowEarnedBadges() {
        launch(extraArguments: ["-seedHistory"])
        let link = element("today.milestones")
        reveal(link)
        link.tap()
        let first = element("badge.firstStep")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        XCTAssertTrue(first.label.contains("Earned"), first.label)
        XCTAssertTrue(element("badge.weekStreak").label.contains("Earned") || element("badge.threeDayStreak").label.contains("Earned"))
        snap("30-Milestones")
    }

    func testScriptureAndEveryField() {
        launch()
        tapTab("Library")
        let link = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Scripture and every field")).firstMatch
        reveal(link)
        link.tap()
        let meditation = element("fields.meditation.limit-of-one-over-x")
        XCTAssertTrue(meditation.waitForExistence(timeout: 10))
        snap("31-Fields-List")
        meditation.tap()
        XCTAssertTrue(element("meditation.formula").waitForExistence(timeout: 10))
        snap("32-Meditation-Limit")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let physics = element("fields.physics")
        reveal(physics)
        physics.tap()
        XCTAssertTrue(element("field.analysis").waitForExistence(timeout: 10))
        let limits = element("field.limits")
        reveal(limits)
        snap("33-Field-Physics")
    }

    func testReadingPlanFromGuide() {
        launch()
        tapTab("Library")
        let link = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Who Almighty God made you to be")).firstMatch
        reveal(link)
        link.tap()
        let hsp = element("guide.highly-sensitive")
        XCTAssertTrue(hsp.waitForExistence(timeout: 10))
        hsp.tap()
        let plan = element("guide.plan.strong-and-sensitive")
        reveal(plan)
        plan.tap()
        let first = element("reading.hsp-gift")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        snap("34-Reading-Plan")
        first.tap()
        XCTAssertTrue(element("reading.bigIdea").waitForExistence(timeout: 10))
        let tryThis = element("reading.tryThis")
        reveal(tryThis)
        snap("35-Reading")
        let complete = element("reading.complete")
        reveal(complete)
        complete.tap()
        XCTAssertTrue(complete.label.contains("Completed"), complete.label)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element("readings.continue").waitForExistence(timeout: 10))
        XCTAssertTrue(element("readings.continue").label.contains("Design your day for calm"), element("readings.continue").label)
    }

    func testWHO5ScoresAndSaves() {
        launch()
        tapTab("Insights")
        let take = element("insights.takeWHO5")
        reveal(take)
        snap("17-Insights")
        take.tap()
        for question in 0..<5 {
            let answer = element("who5.q\(question).a3")
            reveal(answer)
            answer.tap()
        }
        let submit = element("who5.submit")
        reveal(submit)
        submit.tap()
        let score = element("who5.score")
        XCTAssertTrue(score.waitForExistence(timeout: 10))
        XCTAssertEqual(score.label, "60 / 100")
        snap("18-WHO5-Result")
        element("who5.done").tap()
        let saved = element("insights.who5Score")
        reveal(saved)
    }

    func testSettingsHelpAndScience() {
        launch()
        let help = element("today.help")
        XCTAssertTrue(help.waitForExistence(timeout: 10))
        help.tap()
        XCTAssertTrue(element("crisis.list").waitForExistence(timeout: 10))
        if anyElement(containing: "United States").exists {
            let call988 = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label == %@", "Call 988 Suicide & Crisis Lifeline")).firstMatch
            XCTAssertTrue(call988.waitForExistence(timeout: 5), "988 call button is shown")
            XCTAssertTrue(call988.isHittable, "988 call button can be tapped")
            XCTAssertGreaterThan(call988.frame.width, call988.frame.height, "button is a normal horizontal capsule")
        }
        snap("19-Help")
        app.buttons["Done"].firstMatch.tap()
        let settings = element("today.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        XCTAssertTrue(element("settings.aiMode").waitForExistence(timeout: 10))
        snap("20-Settings")
        let science = element("settings.science")
        reveal(science)
        science.tap()
        XCTAssertTrue(app.navigationBars["The science"].waitForExistence(timeout: 10))
        snap("21-Science")
    }

    /// Story 2: the saved data is encrypted; with the lock off the app reopens its saved data with no prompt.
    func testEncryptedDataReopensAndLockSwitchExists() {
        launch()
        let settings = element("today.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let lock = element("settings.faceIDLock")
        reveal(lock)
        XCTAssertTrue(lock.exists, "Lock with Face ID switch is shown")
        XCTAssertEqual(lock.value as? String, "0", "the lock is off by default")
        snap("50-Settings-FaceID-Lock")
        if lock.isEnabled {
            // REQ-13: turning the lock on warns first; Cancel leaves it off.
            lock.tap()
            let warning = anyElement(containing: "Export")
            XCTAssertTrue(warning.waitForExistence(timeout: 5), "the Face ID warning mentions exporting")
            snap("51-Settings-FaceID-Warning")
            app.buttons["Cancel"].firstMatch.tap()
            XCTAssertEqual(lock.value as? String, "0", "Cancel keeps the lock off")
        }
        // Otherwise the simulator has no enrolled Face ID, so the switch is disabled and cannot be tapped.
        app.buttons["settings.done"].firstMatch.tap()
        app.terminate()

        // Relaunch without resetting: the sealed file opens with the device key, no lock screen.
        let again = XCUIApplication()
        again.launchArguments = ["-uiTesting"]
        again.launch()
        app = again
        let greeting = element("today.greeting")
        XCTAssertTrue(greeting.waitForExistence(timeout: 10))
        XCTAssertTrue(greeting.label.contains("Grace"), greeting.label)
        XCTAssertFalse(element("lock.screen").exists)
    }

    func testDaylioImportShowsReport() {
        launch(extraArguments: ["-importSampleDaylio"])
        let result = anyElement(containing: "Imported 60 entries from Daylio")
        XCTAssertTrue(result.waitForExistence(timeout: 10), "Import result is shown")
        snap("40-Daylio-Imported")
        app.alerts.buttons["OK"].firstMatch.tap()

        let settings = element("today.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let importButton = element("settings.importDaylio")
        reveal(importButton)
        snap("41-Settings-Import-Daylio")
        importButton.tap()
        let cancel = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "Document picker opens")
        cancel.tap()
        app.buttons["settings.done"].firstMatch.tap()

        tapTab("Insights")
        XCTAssertTrue(element("insights.stabilityScore").waitForExistence(timeout: 10), "Imported entries feed stability")
        let link = element("insights.daylioReport")
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        XCTAssertTrue(app.navigationBars["Daylio report"].waitForExistence(timeout: 10))
        let entries = element("daylio.entries")
        XCTAssertTrue(entries.waitForExistence(timeout: 5))
        XCTAssertTrue(entries.label.contains("60"), entries.label)
        snap("42-Daylio-Report-Overview")
        for id in ["daylio.monthlyChart", "daylio.pixels", "daylio.stabilityScore", "daylio.stabilityNote",
                   "daylio.weekdays", "daylio.activities", "daylio.goals"] {
            reveal(element(id))
        }
        XCTAssertTrue(anyElement(containing: "not public").exists, "States that Daylio's formula is not public")
        snap("43-Daylio-Report-Details")
    }

    /// Regression: importing from Settings (a sheet) must show its result there, not behind the sheet.
    func testDaylioImportFromSettingsShowsResult() {
        launch(extraArguments: ["-pickSampleDaylio"])
        let settings = element("today.settings")
        XCTAssertTrue(settings.waitForExistence(timeout: 10))
        settings.tap()
        let importButton = element("settings.importDaylio")
        reveal(importButton)
        importButton.tap()
        let result = anyElement(containing: "Imported 60 entries from Daylio")
        XCTAssertTrue(result.waitForExistence(timeout: 10), "Import result shows over Settings")
        snap("44-Settings-Import-Result")
        app.alerts.buttons["OK"].firstMatch.tap()
        importButton.tap()
        XCTAssertTrue(anyElement(containing: "60 were already here").waitForExistence(timeout: 10), "Re-import adds nothing")
        app.alerts.buttons["OK"].firstMatch.tap()
        app.buttons["settings.done"].firstMatch.tap()
        tapTab("Insights")
        XCTAssertTrue(element("insights.daylioReport").waitForExistence(timeout: 10))
    }

    /// The bundled, passphrase-sealed Daylio backup: a wrong passphrase is refused and nothing is imported.
    func testBundledDaylioRefusesWrongPassphrase() {
        launch()
        tapTab("Insights")
        let load = element("insights.loadBundledDaylio")
        XCTAssertTrue(load.waitForExistence(timeout: 10), "Offers to load the bundled backup")
        load.tap()
        let field = app.secureTextFields["vault.passphrase"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        type("WRONG-PASS", into: field)
        app.buttons["vault.open"].firstMatch.tap()
        XCTAssertTrue(anyElement(containing: "Wrong passphrase").waitForExistence(timeout: 30))
        snap("45-Daylio-Vault-Wrong-Passphrase")
        app.buttons["Cancel"].firstMatch.tap()
        XCTAssertFalse(element("insights.daylioReport").exists, "Nothing imported")
    }
}

