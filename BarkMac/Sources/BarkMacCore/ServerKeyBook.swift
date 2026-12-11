import Foundation

/// Device keys remembered per saved server. One server's registration cannot
/// replace another server's key.
enum ServerKeyBook {
    /// The only host this app registers. A legacy single key belongs here.
    static let compatibleAddress = "https://bark.yuanx.me"

    static func canonical(_ address: String) -> String {
        switch AddressDraft.evaluate(address) {
        case let .saved(value):
            return value
        case .cleared, .rejected:
            return ""
        }
    }

    static func key(for address: String, in map: [String: String]) -> String? {
        let id = canonical(address)
        guard !id.isEmpty else { return nil }
        let raw = map[id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    /// Writes one address. Every other address is left as it was.
    static func storing(_ key: String, for address: String, in map: [String: String]) -> [String: String] {
        let id = canonical(address)
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, !trimmed.isEmpty else { return map }
        var next = map
        next[id] = trimmed
        return next
    }

    /// The old single slot was only filled by bark.yuanx.me registration.
    /// It is copied onto that host when the book does not already have one.
    static func adoptingLegacy(_ legacy: String?, into map: [String: String]) -> [String: String] {
        guard key(for: compatibleAddress, in: map) == nil else { return map }
        return storing(legacy ?? "", for: compatibleAddress, in: map)
    }
}
