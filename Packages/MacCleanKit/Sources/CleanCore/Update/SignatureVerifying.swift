import Foundation
import Security

protocol SignatureVerifying: Sendable {
    func isSameSigner(_ candidate: URL, as installed: URL) -> Bool
}

struct CodeSignatureVerifier: SignatureVerifying {
    func isSameSigner(_ candidate: URL, as installed: URL) -> Bool {
        guard let installedCode = code(at: installed), let candidateCode = code(at: candidate) else { return false }
        var requirement: SecRequirement?
        guard SecCodeCopyDesignatedRequirement(installedCode, [], &requirement) == errSecSuccess, let requirement else {
            return false
        }
        let flags = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        guard SecStaticCodeCheckValidity(candidateCode, flags, requirement) == errSecSuccess else { return false }
        if let team = team(of: installedCode) {
            return team == self.team(of: candidateCode)
        }
        return isApple(installedCode) && isApple(candidateCode)
    }

    private func isApple(_ code: SecStaticCode) -> Bool {
        var requirement: SecRequirement?
        guard SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess else { return false }
        return SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSDoNotValidateResources), requirement) == errSecSuccess
    }

    private func code(at url: URL) -> SecStaticCode? {
        var code: SecStaticCode?
        return SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess ? code : nil
    }

    private func team(of code: SecStaticCode) -> String? {
        var information: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(code, flags, &information) == errSecSuccess else { return nil }
        return (information as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
    }
}
