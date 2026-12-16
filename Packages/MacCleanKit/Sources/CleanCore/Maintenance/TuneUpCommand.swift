import Foundation
import SystemTools

enum TuneUpCommand {
    static func privileged(_ task: TuneUpTask) -> String? {
        switch task {
        case .dns:
            "/usr/bin/dscacheutil -flushcache && /usr/bin/killall -HUP mDNSResponder"
        case .spotlight:
            "/usr/bin/mdutil -E /"
        case .snapshots:
            "/usr/bin/tmutil deletelocalsnapshots /"
        case .memory:
            "/usr/sbin/purge"
        case .openWith, .quickLook, .fonts, .disk:
            nil
        }
    }

    static func user(_ task: TuneUpTask) -> [ToolInvocation] {
        switch task {
        case .openWith:
            [ToolInvocation(
                URL(filePath: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"),
                ["-gc", "-f", "-r", "-apps", "system,local,user"],
                timeout: .seconds(300)
            )]
        case .quickLook:
            [["-r"], ["-r", "cache"]].map { ToolInvocation(URL(filePath: "/usr/bin/qlmanage"), $0) }
        case .fonts:
            [ToolInvocation(URL(filePath: "/usr/bin/atsutil"), ["databases", "-removeUser"], timeout: .seconds(120))]
        case .disk:
            [ToolInvocation(URL(filePath: "/usr/sbin/diskutil"), ["verifyVolume", "/"], timeout: .seconds(900))]
        case .dns, .spotlight, .snapshots, .memory:
            []
        }
    }
}
