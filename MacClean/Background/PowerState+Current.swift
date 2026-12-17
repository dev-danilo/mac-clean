import CleanCore
import Foundation
import IOKit.ps

extension PowerState {
    static var current: PowerState {
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        let source = info.flatMap { IOPSGetProvidingPowerSourceType($0)?.takeUnretainedValue() as String? }
        return PowerState(
            isOnBattery: source == kIOPSBatteryPowerValue,
            isLowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled
        )
    }
}
