import SwiftUI
import XCTest
@testable import GlobeTime

/// Larger Text and Reduced Motion: the rules behind the App Store accessibility labels.
final class TypographyScalingTests: XCTestCase {
    func testDefaultTextSizeKeepsTheDesignedSizes() {
        XCTAssertEqual(Typography.scale(for: .large), 1, accuracy: 0.001)
        for style in Typography.Style.allCases {
            XCTAssertEqual(Typography.scaledSize(23, for: .large, maximumScale: style.maximumScale), 23, accuracy: 0.001)
        }
    }

    func testTextGrowsWithEveryStepOfTheSetting() {
        let scales = DynamicTypeSize.allCases.map(Typography.scale(for:))
        XCTAssertEqual(scales, scales.sorted(), "each larger setting is at least as big as the one before")
        XCTAssertLessThan(Typography.scale(for: .xSmall), 1, "the smallest settings shrink text too")
        XCTAssertGreaterThan(Typography.scale(for: .accessibility5), 2.5)
    }

    func testEveryStyleReachesDoubleSizeSoTheLargerTextLabelHolds() {
        for style in Typography.Style.allCases {
            let largest = Typography.scaledSize(20, for: .accessibility5, maximumScale: style.maximumScale)
            XCTAssertGreaterThanOrEqual(largest, 40, "\(style) text should reach 200%")
        }
        XCTAssertGreaterThanOrEqual(Typography.symbolMaximumScale, 2)
    }

    func testBigHeadlinesAreCappedSoTheyFitAPhone() {
        let headline = Typography.scaledSize(40, for: .accessibility5, maximumScale: Typography.Style.display.maximumScale)
        XCTAssertEqual(headline, 80, accuracy: 0.001)
        let body = Typography.scaledSize(16, for: .accessibility5, maximumScale: Typography.Style.body.maximumScale)
        XCTAssertGreaterThan(body / 16, headline / 40, "small text grows more than headlines")
    }
}

final class MotionTests: XCTestCase {
    func testReducedMotionSwapsSpringsForAShortFade() {
        let spring = Animation.spring(response: 0.45, dampingFraction: 0.8)
        XCTAssertEqual(Motion.animation(spring, reduced: false), spring)
        XCTAssertEqual(Motion.animation(spring, reduced: true), .easeInOut(duration: Motion.reducedDuration))
    }

    func testButtonsOnlySquishWhenMotionIsAllowed() {
        XCTAssertEqual(Motion.pressedScale(0.94, isPressed: true, reduced: false), 0.94)
        XCTAssertEqual(Motion.pressedScale(0.94, isPressed: true, reduced: true), 1)
        XCTAssertEqual(Motion.pressedScale(0.94, isPressed: false, reduced: false), 1)
    }

    func testCalmPhysicsSpinsSlowerAndStopsSooner() {
        let standard = GlobePhysics()
        let calm = GlobePhysics.calm
        XCTAssertLessThan(calm.maxAngularVelocity, standard.maxAngularVelocity)
        XCTAssertLessThan(calm.timeToStop(from: calm.maxAngularVelocity), standard.timeToStop(from: standard.maxAngularVelocity))
        XCTAssertLessThan(calm.timeToStop(from: calm.maxAngularVelocity), 6, "a calm spin is over in a few seconds")
        let flick = calm.flick(.still, velocityPointsPerSecond: 10_000, globeRadiusPoints: 200)
        XCTAssertEqual(flick.angularVelocity, calm.maxAngularVelocity, "even a wild flick stays calm")
    }
}

/// Sufficient Contrast: every pair the app draws words or meaningful icons with meets WCAG's ratios.
final class PaletteContrastTests: XCTestCase {
    private func luminance(_ color: RGBAColor) -> Double {
        func channel(_ value: Double) -> Double {
            value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(color.red) + 0.7152 * channel(color.green) + 0.0722 * channel(color.blue)
    }

    private func contrast(_ first: RGBAColor, _ second: RGBAColor) -> Double {
        let (light, dark) = (max(luminance(first), luminance(second)), min(luminance(first), luminance(second)))
        return (light + 0.05) / (dark + 0.05)
    }

    private let white = RGBAColor(hex: 0xFFFFFF)

    func testWordsMeetTheNormalTextRatio() {
        let pairs: [(String, RGBAColor, RGBAColor)] = [
            ("ink on white", Palette.ink, white),
            ("ink on cream", Palette.ink, Palette.cream),
            ("soft ink on white", Palette.inkSoft, white),
            ("soft ink on cream", Palette.inkSoft, Palette.cream),
            ("deep coral on white", Palette.coralDeep, white),
            ("deep coral on cream", Palette.coralDeep, Palette.cream),
            ("white on a deep coral button", white, Palette.coralDeep),
        ] + [Palette.mint, Palette.sky, Palette.peach, Palette.lavender, Palette.sunshine].map {
            ("ink on a pastel chip or button", Palette.ink, $0)
        }
        for (name, text, background) in pairs {
            XCTAssertGreaterThanOrEqual(contrast(text, background), 4.5, name)
        }
    }

    func testIconsAndOutlinesMeetTheGraphicsRatio() {
        XCTAssertGreaterThanOrEqual(contrast(Palette.starGold, Palette.cream), 3, "filled star outline")
        XCTAssertGreaterThanOrEqual(contrast(Palette.starGold, white), 3, "filled star outline")
        XCTAssertGreaterThanOrEqual(contrast(Palette.coralDeep, Palette.skyBottom), 3, "coral icons on the sky")
    }

    func testPastelCoralIsTooLightForWordsWhichIsWhyTheLinterBansIt() {
        XCTAssertLessThan(contrast(Palette.coral, white), 3)
    }
}

@MainActor
final class AccessibleModeTests: XCTestCase {
    private var controller: GlobeController!
    private var landings: [GeoCoordinate] = []
    private var interactions = 0
    private var rests = 0

    override func setUp() async throws {
        controller = GlobeController(scene: GlobeScene(texture: nil), initialCenter: GeoCoordinate(latitude: 20, longitude: 10),
                                     generator: SeededRandomNumberGenerator(seed: 7))
        controller.coordinateResolver = { [unowned self] _ in self.controller.centerCoordinate }
        controller.radiusResolver = { 200 }
        landings = []
        interactions = 0
        rests = 0
        controller.onLanding = { [unowned self] in self.landings.append($0) }
        controller.onInteractionStarted = { [unowned self] in self.interactions += 1 }
        controller.onRest = { [unowned self] in self.rests += 1 }
        controller.acceptsTouches = false
    }

    func testTheGlobeIgnoresTapsAndFlicks() {
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        controller.touchEnded(at: CGPoint(x: 100, y: 100), time: 0.1)
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 1)
        controller.touchMoved(to: CGPoint(x: 300, y: 100), time: 1.05)
        controller.touchEnded(at: CGPoint(x: 300, y: 100), time: 1.06)
        XCTAssertTrue(landings.isEmpty)
        XCTAssertEqual(interactions, 0)
        XCTAssertFalse(controller.isSpinning)
    }

    func testATouchDuringAButtonSpinDoesNotStopIt() {
        controller.spinAndStopByItself()
        controller.touchBegan(at: CGPoint(x: 100, y: 100), time: 0)
        XCTAssertTrue(controller.isAutoSpinning)
        XCTAssertTrue(landings.isEmpty)
    }

    func testTheButtonSpinSlowsAndLandsByItselfAfterTheSetTime() {
        controller.spinAndStopByItself()
        XCTAssertTrue(controller.isSpinning)
        XCTAssertEqual(interactions, 1)
        var lastSpeed = abs(controller.spin.angularVelocity)
        XCTAssertGreaterThan(lastSpeed, 0)
        let frame = 1.0 / 60
        var elapsed = 0.0
        while elapsed + frame < GlobeController.autoSpinDuration - frame {
            controller.advance(by: frame)
            elapsed += frame
            XCTAssertLessThanOrEqual(abs(controller.spin.angularVelocity), lastSpeed)
            lastSpeed = abs(controller.spin.angularVelocity)
        }
        XCTAssertTrue(controller.isSpinning, "it keeps turning until the set time")
        XCTAssertTrue(landings.isEmpty)

        controller.advance(by: 2 * frame)
        XCTAssertFalse(controller.isSpinning)
        XCTAssertEqual(landings.count, 1)
        XCTAssertEqual(rests, 0, "a button spin always lands")
        let distance = SphereMath.angularDistance(landings[0], controller.centerCoordinate) * 180 / .pi
        XCTAssertLessThanOrEqual(distance, GlobeController.autoLandingMaxDegrees + 1e-6, "the pin lands where it can be seen")
    }

    func testCalmPhysicsNeverStopsAButtonSpinEarly() {
        controller.reducesMotion = true
        controller.spinAndStopByItself()
        XCTAssertLessThanOrEqual(abs(controller.spin.angularVelocity), GlobePhysics.calm.maxAngularVelocity)
        controller.advance(by: GlobeController.autoSpinDuration - 0.05)
        XCTAssertTrue(controller.isSpinning)
        XCTAssertTrue(landings.isEmpty)
    }

    func testLandingsAreRandomAndStayOnTheVisibleSide() {
        let center = controller.centerCoordinate
        let spots = (0..<300).map { _ in controller.randomVisibleCoordinate() }
        let degrees = spots.map { SphereMath.angularDistance($0, center) * 180 / .pi }
        XCTAssertLessThanOrEqual(degrees.max() ?? 0, GlobeController.autoLandingMaxDegrees + 1e-6)
        XCTAssertGreaterThan(degrees.max() ?? 0, 35, "landings reach out toward the edge of the visible cap")
        XCTAssertEqual(Set(spots.map { "\(Int($0.latitude)),\(Int($0.longitude))" }).count, spots.count, accuracy: 30,
                       "the same spot does not come up again and again")
    }

    func testDestinationFollowsAGreatCircle() {
        let east = SphereMath.destination(from: GeoCoordinate(latitude: 0, longitude: 0), angularDistance: .pi / 6, bearing: .pi / 2)
        XCTAssertEqual(east.latitude, 0, accuracy: 1e-9)
        XCTAssertEqual(east.longitude, 30, accuracy: 1e-9)
        let north = SphereMath.destination(from: GeoCoordinate(latitude: 10, longitude: 20), angularDistance: .pi / 12, bearing: 0)
        XCTAssertEqual(north.latitude, 25, accuracy: 1e-9)
        XCTAssertEqual(north.longitude, 20, accuracy: 1e-9)
        let wrapped = SphereMath.destination(from: GeoCoordinate(latitude: 0, longitude: 170), angularDistance: .pi / 9, bearing: .pi / 2)
        XCTAssertEqual(wrapped.longitude, -170, accuracy: 1e-9)
    }

    func testSettingPersistsAndTheLaunchFlagParses() {
        let store = InMemoryStore()
        let settings = AppSettings(store: store)
        XCTAssertFalse(settings.accessibleMode)
        settings.accessibleMode = true
        XCTAssertTrue(AppSettings(store: store).accessibleMode)
        XCTAssertTrue(AppConfiguration.parse(arguments: ["app", "-accessibleMode"]).accessibleMode)
        XCTAssertFalse(AppConfiguration.parse(arguments: ["app"]).accessibleMode)
    }
}
