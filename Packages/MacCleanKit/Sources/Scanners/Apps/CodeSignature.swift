import Foundation
import Security

enum CodeSignature {
    struct Details {
        let team: String?
        let entitlements: [String: Any]
    }

    static func team(of url: URL) -> String? {
        details(of: url)?.team
    }

    static func details(of url: URL) -> Details? {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        guard
            SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
            SecRequirementCreateWithString("anchor apple generic" as CFString, [], &requirement) == errSecSuccess,
            SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSDoNotValidateResources), requirement) == errSecSuccess
        else { return nil }
        var information: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation | kSecCSRequirementInformation)
        guard SecCodeCopySigningInformation(code, flags, &information) == errSecSuccess, let values = information as? [String: Any] else {
            return nil
        }
        return Details(
            team: values[kSecCodeInfoTeamIdentifier as String] as? String,
            entitlements: values[kSecCodeInfoEntitlementsDict as String] as? [String: Any] ?? [:]
        )
    }
}
