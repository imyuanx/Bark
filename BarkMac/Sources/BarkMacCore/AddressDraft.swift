import Foundation

enum AddressDraft {
    enum Result: Equatable {
        case cleared
        case saved(String)
        case rejected(String)
    }

    /// Validates a server address for local storage. This does not open a connection.
    static func evaluate(_ raw: String) -> Result {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .cleared
        }
        guard let components = URLComponents(string: trimmed),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              !host.isEmpty
        else {
            return .rejected("请填写带主机名的 http 或 https 地址。")
        }
        var normalized = trimmed
        while normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return .saved(normalized)
    }
}
