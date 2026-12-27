import Foundation

final class TemperatureSensors: @unchecked Sendable {
    static let shared = TemperatureSensors()

    private typealias Create = @convention(c) (CFAllocator?) -> Unmanaged<AnyObject>?
    private typealias SetMatching = @convention(c) (AnyObject, CFDictionary) -> Int32
    private typealias CopyServices = @convention(c) (AnyObject) -> Unmanaged<CFArray>?
    private typealias CopyProperty = @convention(c) (AnyObject, CFString) -> Unmanaged<AnyObject>?
    private typealias CopyEvent = @convention(c) (AnyObject, Int64, Int32, Int64) -> Unmanaged<AnyObject>?
    private typealias FloatValue = @convention(c) (AnyObject, Int32) -> Double

    private static let temperatureEvent: Int64 = 15

    private let lock = NSLock()
    private var client: AnyObject?
    private var sensors: [(name: String, service: AnyObject)] = []
    private var copyEvent: CopyEvent?
    private var floatValue: FloatValue?

    private init() {
        guard
            let library = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW),
            let create = Self.symbol("IOHIDEventSystemClientCreate", in: library, as: Create.self),
            let setMatching = Self.symbol("IOHIDEventSystemClientSetMatching", in: library, as: SetMatching.self),
            let copyServices = Self.symbol("IOHIDEventSystemClientCopyServices", in: library, as: CopyServices.self),
            let copyProperty = Self.symbol("IOHIDServiceClientCopyProperty", in: library, as: CopyProperty.self),
            let client = create(kCFAllocatorDefault)?.takeRetainedValue()
        else { return }
        _ = setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = copyServices(client)?.takeRetainedValue() as [AnyObject]? ?? []
        self.client = client
        var seen: Set<String> = []
        sensors = services.compactMap { service in
            guard
                let name = copyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String,
                ComponentTemperatures.reads(name), seen.insert(name).inserted
            else { return nil }
            return (name, service)
        }
        copyEvent = Self.symbol("IOHIDServiceClientCopyEvent", in: library, as: CopyEvent.self)
        floatValue = Self.symbol("IOHIDEventGetFloatValue", in: library, as: FloatValue.self)
    }

    func readings() -> [SensorReading] {
        lock.withLock {
            guard let copyEvent, let floatValue else { return [] }
            return sensors.compactMap { sensor in
                copyEvent(sensor.service, Self.temperatureEvent, 0, 0).map {
                    let celsius = floatValue($0.takeRetainedValue(), Int32(Self.temperatureEvent << 16))
                    return SensorReading(name: sensor.name, celsius: celsius)
                }
            }
        }
    }

    private static func symbol<T>(_ name: String, in library: UnsafeMutableRawPointer, as type: T.Type) -> T? {
        dlsym(library, name).map { unsafeBitCast($0, to: type) }
    }
}
