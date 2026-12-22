import XCTest

/// Captures the App Store screenshots. Skipped in normal test runs; `make screenshots` sets
/// GT_SCREENSHOT_DIR (and GT_SCREENSHOT_PREFIX, e.g. "iphone-6.9") through TEST_RUNNER_ variables.
final class AppStoreScreenshots: GlobeTimeUITestCase {
    private var directory: URL!
    private var prefix = "screen"

    override func setUpWithError() throws {
        try super.setUpWithError()
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["GT_SCREENSHOT_DIR"], !path.isEmpty else {
            throw XCTSkip("Set GT_SCREENSHOT_DIR (make screenshots) to capture App Store screenshots.")
        }
        directory = URL(fileURLWithPath: path)
        prefix = environment["GT_SCREENSHOT_PREFIX"] ?? prefix
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
    }

    private func capture(_ name: String, waitForStreakBanner: Bool = true) throws {
        if waitForStreakBanner {
            // The day's first fact shows a streak cheer for 5 seconds over the globe; shoot after it fades.
            let banner = element("streak.banner")
            let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: banner)
            wait(for: [gone], timeout: 10)
        }
        sleep(2) // let springs, the pin drop, and the globe's turn settle
        let url = directory.appendingPathComponent("\(prefix)-\(name).png")
        try uprightPNG(screen.screenshot().image).write(to: url)
    }

    /// The screen to shoot. On iPhone Duo, `XCUIScreen.main` is the small outer screen even when the phone is
    /// open, so GT_SCREENSHOT_SCREEN=largest picks the big inner screen instead.
    private var screen: XCUIScreen {
        guard ProcessInfo.processInfo.environment["GT_SCREENSHOT_SCREEN"] == "largest" else { return XCUIScreen.main }
        return XCUIScreen.screens.max { area(of: $0) < area(of: $1) } ?? XCUIScreen.main
    }

    private func area(of screen: XCUIScreen) -> CGFloat {
        let size = screen.screenshot().image.size
        return size.width * size.height
    }

    /// Landscape screenshots arrive as portrait pixels plus an orientation tag, which App Store Connect
    /// may ignore. Redraw so the pixels themselves are upright, with no tag and no alpha channel.
    private func uprightPNG(_ image: UIImage) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        return UIGraphicsImageRenderer(size: image.size, format: format).pngData { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// 1. The hero shot: Japan, with a fact read aloud.
    func test01Fact() throws {
        launchAsExplorer("Maya:girl:growing", center: (latitude: 36.5, longitude: 138.5))
        landAndChoose("country")
        try capture("01-fact")
    }

    /// 2. Meet the country: flag, capital, and how to say hello.
    func test02CountryOverview() throws {
        launchAsExplorer("Maya:girl:growing", center: (latitude: 0.5, longitude: 37.9))
        globe.tap()
        XCTAssertTrue(element("landing.overview").waitForExistence(timeout: 5))
        try capture("02-overview")
    }

    /// 3. Big letters for brand-new readers.
    func test03StarterReader() throws {
        launchAsExplorer("Leo:boy:starter", center: (latitude: -10.0, longitude: -52.0))
        landAndChoose("country")
        try capture("03-starter")
    }

    /// 4. A quiz built from facts the explorer has mastered.
    func test04Quiz() throws {
        launchAsExplorer("Maya:girl:growing", extraArguments: ["-masteredPlace", "country-ita"])
        app.buttons["quiz.button"].tap()
        XCTAssertTrue(element("quiz.question").waitForExistence(timeout: 5))
        try capture("04-quiz", waitForStreakBanner: false)
    }

    /// 5. Each child has an explorer.
    func test05Explorers() throws {
        app.launchArguments += ["-explorer", "Maya:girl", "-explorer", "Leo:boy", "-explorer", "Ava:girl:starter"]
        app.launch()
        XCTAssertTrue(app.staticTexts["picker.title"].waitForExistence(timeout: 20))
        try capture("05-explorers", waitForStreakBanner: false)
    }

    /// 6. Daily streaks in the Explorer Log.
    func test06ExplorerLog() throws {
        launchAsExplorer("Maya:girl:growing", center: (latitude: 46.5, longitude: 2.5),
                         extraArguments: ["-pastStreakDays", "6", "-masteredPlace", "country-fra"])
        landAndChoose("country")
        element("explorer.chip").tap()
        XCTAssertTrue(app.buttons["log.switch"].waitForExistence(timeout: 5))
        try capture("06-log")
    }
}
