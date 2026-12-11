import Foundation
import ServiceManagement

/// Login item state comes from the system, not from a second saved switch.
enum LoginItemPolicy {
    struct Status: Equatable {
        var isOn: Bool
        var note: String?
    }

    static func current() -> Status {
        guard #available(macOS 13.0, *) else {
            return Status(isOn: false, note: nil)
        }
        switch SMAppService.mainApp.status {
        case .enabled:
            return Status(isOn: true, note: nil)
        case .requiresApproval:
            return Status(isOn: true, note: EverydayCopy.launchAtLoginNeedsSystem)
        case .notRegistered, .notFound:
            return Status(isOn: false, note: nil)
        @unknown default:
            return Status(isOn: false, note: nil)
        }
    }

    /// Turns the login item on or off. Returns a short note when the system
    /// still needs a decision, or when the change did not apply.
    static func setEnabled(_ enabled: Bool) -> String? {
        guard #available(macOS 13.0, *) else {
            return nil
        }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                let status = SMAppService.mainApp.status
                if status == .enabled || status == .requiresApproval {
                    try SMAppService.mainApp.unregister()
                }
            }
            return current().note
        } catch {
            return "没能更改登录时打开"
        }
    }
}
