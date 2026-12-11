import CommonCrypto
import CryptoKit
import Foundation

/// Decrypts a Bark `ciphertext` field with this app's own settings.
/// AES-GCM uses CryptoKit. CBC and ECB use CommonCrypto, matching the iOS key rules:
/// the key and IV are the UTF-8 bytes of the saved strings.
enum PushDecryptor {
    static func applying(userInfo: [String: Any], settings: CryptoSettings?) -> [String: Any] {
        guard let ciphertext = userInfo["ciphertext"] as? String,
              !ciphertext.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return userInfo
        }
        guard var settings else {
            return failed("还没有加密密钥")
        }
        if let iv = userInfo["iv"] as? String {
            let trimmed = iv.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                settings.iv = trimmed
            }
        }
        do {
            let text = try decrypt(ciphertext, settings: settings)
            guard let data = text.data(using: .utf8),
                  let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return failed("没能解密")
            }
            return merged(object, keeping: userInfo)
        } catch {
            return failed("没能解密")
        }
    }

    static func decrypt(_ ciphertext: String, settings: CryptoSettings) throws -> String {
        guard settings.problem() == nil else { throw DecryptFailure() }
        guard let data = Data(base64Encoded: ciphertext, options: .ignoreUnknownCharacters) else {
            throw DecryptFailure()
        }
        let key = Data(settings.key.utf8)
        let iv = Data(settings.iv.utf8)
        let plain: Data
        if settings.mode == "GCM" {
            plain = try openGCM(data: data, key: key, iv: iv)
        } else {
            plain = try openBlock(data: data, key: key, iv: iv, settings: settings)
        }
        guard let text = String(data: plain, encoding: .utf8) else { throw DecryptFailure() }
        return text
    }

    private static func openGCM(data: Data, key: Data, iv: Data) throws -> Data {
        guard data.count > 16 else { throw DecryptFailure() }
        let tag = data.suffix(16)
        let cipher = data.prefix(data.count - 16)
        let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: iv), ciphertext: cipher, tag: tag)
        return try AES.GCM.open(box, using: SymmetricKey(data: key))
    }

    private static func openBlock(data: Data, key: Data, iv: Data, settings: CryptoSettings) throws -> Data {
        var options = CCOptions(0)
        if settings.padding == "pkcs7" {
            options |= CCOptions(kCCOptionPKCS7Padding)
        }
        if settings.mode == "ECB" {
            options |= CCOptions(kCCOptionECBMode)
        }
        var output = Data(count: data.count + kCCBlockSizeAES128)
        let outputCapacity = output.count
        let inputCount = data.count
        let keyLength = key.count
        var written = 0
        let status = output.withUnsafeMutableBytes { outBytes in
            data.withUnsafeBytes { inBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            options,
                            keyBytes.baseAddress,
                            keyLength,
                            settings.mode == "ECB" ? nil : ivBytes.baseAddress,
                            inBytes.baseAddress,
                            inputCount,
                            outBytes.baseAddress,
                            outputCapacity,
                            &written
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { throw DecryptFailure() }
        return output.prefix(written)
    }

    private static func merged(_ object: [String: Any], keeping original: [String: Any]) -> [String: Any] {
        var result = original
        result.removeValue(forKey: "ciphertext")
        var alert = (result["aps"] as? [String: Any])?["alert"] as? [String: Any] ?? [:]
        for (key, value) in object {
            let name = key.lowercased()
            let text = stringValue(value)
            result[name] = text
            if name == "title" || name == "subtitle" || name == "body" {
                alert[name] = text
            }
        }
        var aps = result["aps"] as? [String: Any] ?? [:]
        aps["alert"] = alert
        result["aps"] = aps
        return result
    }

    private static func stringValue(_ value: Any) -> String {
        if let text = value as? String { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return ""
    }

    private static func failed(_ message: String) -> [String: Any] {
        [
            "aps": ["alert": ["title": "没能解密", "body": message]],
            "title": "没能解密",
            "body": message
        ]
    }
}

private struct DecryptFailure: Error {}
