import Foundation

public struct SimulatorDevice: Equatable, Sendable {
    public let identifier: String
    public let name: String
    public let runtime: String
}

public enum SimulatorList {
    public static func unavailableDevices(using runner: any ToolRunning, tools: DeveloperTools) async -> [SimulatorDevice]? {
        guard let simctl = tools.simctl else { return nil }
        let invocation = ToolInvocation(
            simctl, ["list", "--json", "devices", "unavailable"], environment: tools.simulatorEnvironment, timeout: .seconds(30)
        )
        guard let output = try? await runner.run(invocation), output.succeeded else { return nil }
        return unavailableDevices(in: Data(output.standardOutput.utf8))
    }

    public static func unavailableDevices(in json: Data) -> [SimulatorDevice] {
        guard
            let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
            let runtimes = root["devices"] as? [String: [[String: Any]]]
        else { return [] }
        return runtimes.flatMap { runtime, devices in
            devices.compactMap { device -> SimulatorDevice? in
                guard
                    device["isAvailable"] as? Bool == false,
                    let identifier = device["udid"] as? String, isDeviceIdentifier(identifier)
                else { return nil }
                return SimulatorDevice(identifier: identifier, name: device["name"] as? String ?? identifier, runtime: runtimeName(runtime))
            }
        }
        .sorted { ($0.runtime, $0.name, $0.identifier) < ($1.runtime, $1.name, $1.identifier) }
    }

    public static func isDeviceIdentifier(_ text: String) -> Bool {
        !text.isEmpty && text.allSatisfy { $0.isHexDigit || $0 == "-" }
    }

    private static func runtimeName(_ identifier: String) -> String {
        let last = identifier.split(separator: ".").last.map(String.init) ?? identifier
        let parts = last.split(separator: "-")
        guard let platform = parts.first, parts.count > 1 else { return last }
        return "\(platform) \(parts.dropFirst().joined(separator: "."))"
    }
}
