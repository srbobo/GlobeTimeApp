import XCTest
@testable import GlobeTime

@MainActor
final class DeviceConditionsTests: XCTestCase {
    func testOnlySeriousHeatOrLowPowerSavesPower() {
        XCTAssertFalse(DeviceConditions.normal.shouldSavePower)
        XCTAssertFalse(DeviceConditions(thermalState: .fair).shouldSavePower, "a little warm is normal")
        XCTAssertTrue(DeviceConditions(thermalState: .serious).isHot)
        XCTAssertTrue(DeviceConditions(thermalState: .critical).shouldSavePower)
        XCTAssertTrue(DeviceConditions(isLowPowerMode: true).shouldSavePower)
    }

    func testMonitorFollowsPowerAndHeatNotifications() {
        let center = NotificationCenter()
        var current = DeviceConditions.normal
        let monitor = DeviceConditionsMonitor(center: center) { current }
        var changes: [DeviceConditions] = []
        monitor.onChange = { changes.append($0) }

        current.isLowPowerMode = true
        center.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        XCTAssertEqual(monitor.conditions, current)

        current.thermalState = .serious
        center.post(name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
        center.post(name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
        XCTAssertEqual(changes.count, 2, "repeated notifications without a change are ignored")
        XCTAssertTrue(monitor.conditions.isHot)
    }

    func testFixedConditionsIgnoreTheDevice() {
        let center = NotificationCenter()
        let monitor = DeviceConditionsMonitor(fixed: DeviceConditions(isLowPowerMode: true), center: center) { .normal }
        center.post(name: .NSProcessInfoPowerStateDidChange, object: nil)
        monitor.refresh()
        XCTAssertTrue(monitor.conditions.isLowPowerMode)
    }

    func testGlobeTextureFollowsDeviceAndMemory() {
        let gib: UInt64 = 1_073_741_824
        XCTAssertEqual(GlobeQuality.textureWidth(isPad: true, physicalMemory: 8 * gib), 4096)
        XCTAssertEqual(GlobeQuality.textureWidth(isPad: true, physicalMemory: 4 * gib), 2048, "3–4 GB iPads keep a lighter map")
        XCTAssertEqual(GlobeQuality.textureWidth(isPad: false, physicalMemory: 12 * gib), 2048)
    }

    func testGlobeDrawsLighterWhileSavingPower() {
        XCTAssertEqual(GlobeQuality.framesPerSecond(.normal), 60)
        XCTAssertEqual(GlobeQuality.multisamples(.normal), 4)
        let saving = DeviceConditions(isLowPowerMode: true)
        XCTAssertEqual(GlobeQuality.framesPerSecond(saving), 30)
        XCTAssertEqual(GlobeQuality.multisamples(saving), 2)
    }

    // MARK: - Voice

    func testAutomaticHandsReadingToAppleVoiceWhileSavingPower() {
        let lowPower = VoiceCapability.plan(preference: .automatic, hardware: nil, measuredTooSlow: false, loadFailure: nil,
                                            conditions: DeviceConditions(isLowPowerMode: true))
        XCTAssertEqual(lowPower, VoicePlan(engine: .system, limitation: .lowPowerMode))
        let hot = VoiceCapability.plan(preference: .automatic, hardware: nil, measuredTooSlow: false, loadFailure: nil,
                                       conditions: DeviceConditions(thermalState: .critical))
        XCTAssertEqual(hot, VoicePlan(engine: .system, limitation: .tooHot))
        let natural = VoiceCapability.plan(preference: .natural, hardware: nil, measuredTooSlow: false, loadFailure: nil,
                                           conditions: DeviceConditions(isLowPowerMode: true, thermalState: .critical))
        XCTAssertEqual(natural.engine, .natural, "choosing the natural voice keeps it")
    }

    func testOnlySlownessAndFailuresCanBeRetried() {
        XCTAssertTrue(VoiceLimitation.tooSlow.canRetry)
        XCTAssertTrue(VoiceLimitation.failedToLoad("x").canRetry)
        for limitation in [VoiceLimitation.lowPowerMode, .tooHot, .simulator, .missingModels, .notEnoughMemory(gigabytes: 4)] {
            XCTAssertFalse(limitation.canRetry)
        }
        XCTAssertFalse(VoiceLimitation.lowPowerMode.isPermanent)
        XCTAssertTrue(VoiceLimitation.lowPowerMode.explanation(device: "iPad").contains("Low Power Mode"))
        XCTAssertTrue(VoiceLimitation.tooHot.explanation(device: "iPad").contains("iPad is warm"))
    }

    func testParsesSimulatedConditions() {
        XCTAssertEqual(AppConfiguration.parse(arguments: ["-deviceConditions", "lowPower"]).simulatedConditions,
                       DeviceConditions(isLowPowerMode: true))
        XCTAssertEqual(AppConfiguration.parse(arguments: ["-deviceConditions", "hot"]).simulatedConditions?.isHot, true)
        XCTAssertNil(AppConfiguration.parse(arguments: ["-deviceConditions", "cozy"]).simulatedConditions)
    }

    func testSpeedIsNotJudgedWhileThrottled() {
        var configuration = AppConfiguration()
        configuration.isUITesting = true
        configuration.simulatedConditions = DeviceConditions(thermalState: .serious)
        let model = AppModel(configuration: configuration)
        XCTAssertEqual(model.voicePlan, VoicePlan(engine: .system, limitation: .tooHot))
        for _ in 0...VoiceSpeedMonitor.sentencesNeeded {
            model.recordVoiceSpeed(audioSeconds: 1, workSeconds: 10)
        }
        XCTAssertFalse(model.settings.naturalVoiceTooSlow, "a hot device is slow for a while, not for good")
    }
}
