import Foundation

/// Extra server addresses the person has saved. The active address stays separate.
enum SavedServers {
    static let limit = 12

    static func adding(_ address: String, to list: [String]) -> [String] {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return list }
        var next = list.filter { $0 != trimmed }
        next.insert(trimmed, at: 0)
        if next.count > limit {
            next = Array(next.prefix(limit))
        }
        return next
    }

    static func removing(_ address: String, from list: [String]) -> [String] {
        list.filter { $0 != address }
    }
}
