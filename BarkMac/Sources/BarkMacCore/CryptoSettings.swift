import Foundation

/// Encryption settings for a Bark ciphertext payload. The key is this app's own.
struct CryptoSettings: Codable, Equatable {
    var algorithm: String
    var mode: String
    var padding: String
    var key: String
    var iv: String

    static let algorithms = ["AES128", "AES192", "AES256"]
    static let modes = ["CBC", "ECB", "GCM"]
    static let paddings = ["pkcs7", "noPadding"]

    enum Problem: Equatable {
        case algorithm
        case mode
        case padding
        case keyLength(Int)
        case ivLength(Int)
    }

    func problem() -> Problem? {
        let lengths = ["AES128": 16, "AES192": 24, "AES256": 32]
        guard let keyLength = lengths[algorithm] else { return .algorithm }
        guard Self.modes.contains(mode) else { return .mode }
        guard Self.paddings.contains(padding) else { return .padding }
        guard key.count == keyLength else { return .keyLength(keyLength) }
        if mode == "CBC", iv.count != 16 { return .ivLength(16) }
        if mode == "GCM", iv.count != 12 { return .ivLength(12) }
        return nil
    }

    func message() -> String? {
        switch problem() {
        case .algorithm:
            return "算法不正确"
        case .mode:
            return "模式不正确"
        case .padding:
            return "填充不正确"
        case let .keyLength(count):
            return "密钥需要 \(count) 个字符"
        case let .ivLength(count):
            return "初始向量需要 \(count) 个字符"
        case nil:
            return nil
        }
    }
}

struct SharedSettingsFile: Codable, Equatable {
    var archiveReceived: Bool
    var crypto: CryptoSettings?
    /// Bundled preset name, without `.caf`. Empty means the system sound.
    var notificationSound: String?
}
