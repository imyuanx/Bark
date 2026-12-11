import AppKit

enum SoundPlayback {
    @discardableResult
    static func play(userInfo: [AnyHashable: Any], directory: URL) -> Bool {
        var fields = ReceivedUserInfo.normalize(userInfo)
        if let data = UserDefaults.standard.data(forKey: AppStorageKeys.cryptoSettings),
           let settings = try? JSONDecoder().decode(CryptoSettings.self, from: data),
           settings.problem() == nil {
            fields = PushDecryptor.applying(userInfo: fields, settings: settings)
        }
        let named = fields["sound"] as? String
            ?? ((fields["aps"] as? [String: Any])?["sound"] as? String)
        guard let named, let url = SoundLibrary.existingFile(named: named, in: directory) else {
            return false
        }
        guard let sound = NSSound(contentsOf: url, byReference: true) else {
            return false
        }
        sound.play()
        return true
    }

    /// Preview a bundled Bark preset. Incoming pushes still use the system sound for these files.
    @discardableResult
    static func playPreset(_ name: String) -> Bool {
        guard SoundLibrary.presetNames.contains(name),
              let url = Bundle.main.url(forResource: name, withExtension: "caf"),
              let sound = NSSound(contentsOf: url, byReference: true) else {
            return false
        }
        sound.play()
        return true
    }
}
