import AppKit
import ApplicationServices

let arguments = CommandLine.arguments.dropFirst()
let bundleID = arguments.first ?? "local.macclean"
let roles = Set(arguments.dropFirst())

guard AXIsProcessTrusted() else {
    print("Allow the terminal in System Settings › Privacy & Security › Accessibility.")
    exit(1)
}
guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else {
    print("\(bundleID) is not running.")
    exit(1)
}

func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}

func describe(_ element: AXUIElement) -> String {
    let role = attribute(element, kAXRoleAttribute) as? String ?? "?"
    let fields = [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute]
        .compactMap { attribute(element, $0).map { "\($0)" } }
        .filter { !$0.isEmpty }
    return ([role] + fields).joined(separator: " · ")
}

func walk(_ element: AXUIElement, depth: Int) {
    let role = attribute(element, kAXRoleAttribute) as? String ?? ""
    if role == kAXMenuBarRole { return }
    if roles.isEmpty || roles.contains(role) {
        print(String(repeating: "  ", count: roles.isEmpty ? depth : 0) + describe(element))
    }
    for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
        walk(child, depth: depth + 1)
    }
}

walk(AXUIElementCreateApplication(app.processIdentifier), depth: 0)
