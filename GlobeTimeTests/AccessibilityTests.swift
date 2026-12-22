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
