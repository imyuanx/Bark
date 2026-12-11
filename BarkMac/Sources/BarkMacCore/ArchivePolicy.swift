import Foundation

/// Whether a received push is kept. The payload `isarchive` overrides the switch.
enum ArchivePolicy {
    static let defaultOn = true

    static func shouldStore(preferenceOn: Bool, payloadFlag: String?) -> Bool {
        switch payloadFlag?.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "1":
            return true
        case "0":
            return false
        default:
            return preferenceOn
        }
    }
}
