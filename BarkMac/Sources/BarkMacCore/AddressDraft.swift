import Foundation

enum AddressDraft {
    enum Result: Equatable {
        case cleared
        case saved(String)
        case rejected(String)
    }

    /// Validates a server address for local storage. This does not open a connection.
    /// A bare host such as `bark.yuanx.me` is saved as `https://bark.yuanx.me`.
    /// A full `http://` or `https://` URL is kept, aside from a trailing slash.
    static func evaluate(_ raw: String) -> Result {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return .cleared
        }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              let host = components.host,
              !host.isEmpty,
              host == "localhost" || host.contains(".")
        else {
            return .rejected("请填写主机名，或完整的 http / https 地址。")
        }
        var normalized = candidate
        while normalized.hasSuffix("/") {
            normalized.removeLast()
        }
        return .saved(normalized)
    }
}
