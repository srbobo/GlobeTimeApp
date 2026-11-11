import Foundation
import Observation

/// How the device is doing right now: Low Power Mode and heat change during a session,
/// unlike memory or chip, so Globe Time watches them and eases off while they last.
struct DeviceConditions: Equatable, Sendable {
    var isLowPowerMode = false
    var thermalState: ProcessInfo.ThermalState = .nominal

    static let normal = DeviceConditions()

    /// Hot enough that iOS is slowing the chip down.
    var isHot: Bool { thermalState == .serious || thermalState == .critical }

    /// True while the app should save power: Apple's voice reads and the globe draws more simply.
    var shouldSavePower: Bool { isLowPowerMode || isHot }

    static func current(_ info: ProcessInfo = .processInfo) -> DeviceConditions {
        DeviceConditions(isLowPowerMode: info.isLowPowerModeEnabled, thermalState: info.thermalState)
    }
}

/// Keeps `conditions` current from ProcessInfo's power and thermal notifications.
@MainActor
@Observable
final class DeviceConditionsMonitor {
    private(set) var conditions: DeviceConditions
    @ObservationIgnored var onChange: ((DeviceConditions) -> Void)?
    @ObservationIgnored private let read: () -> DeviceConditions
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// `fixed` pins the conditions (UI tests); otherwise they are read from the device.
    init(fixed: DeviceConditions? = nil, center: NotificationCenter = .default,
         read: @escaping () -> DeviceConditions = { DeviceConditions.current() }) {
        self.read = fixed.map { value in { value } } ?? read
        conditions = self.read()
        guard fixed == nil else { return }
        let names: [Notification.Name] = [.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification]
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
    }

    func refresh() {
        let latest = read()
        guard latest != conditions else { return }
        conditions = latest
        onChange?(latest)
    }

    // No deinit: the monitor lives as long as the app model, and observers hold it weakly.
}

/// How detailed the globe is, from what the device can afford.
enum GlobeQuality {
    /// iPads with 6 GB or more get the sharp 4096-pixel map; everything else gets 2048,
    /// which keeps 3–4 GB iPads (big screens, little memory) from spending ~45 MB on the map.
    static func textureWidth(isPad: Bool, physicalMemory: UInt64) -> Int {
        isPad && physicalMemory >= VoiceCapability.minimumPhysicalMemory ? 4096 : 2048
    }

    static func framesPerSecond(_ conditions: DeviceConditions) -> Int {
        conditions.shouldSavePower ? 30 : 60
    }

    /// Multisampling samples: 4 normally, 2 while saving power.
    static func multisamples(_ conditions: DeviceConditions) -> Int {
        conditions.shouldSavePower ? 2 : 4
    }
}
