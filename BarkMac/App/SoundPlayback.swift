import AppKit

enum SoundPlayback {
    /// Only one preview or custom file plays at a time.
    private static var current: NSSound?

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
        return start(url)
    }

    /// Plays the preset this Mac selected when the push does not name its own sound.
    @discardableResult
    static func playSavedPreset(userInfo: [AnyHashable: Any], saved: String) -> Bool {
        var fields = ReceivedUserInfo.normalize(userInfo)
        if let data = UserDefaults.standard.data(forKey: AppStorageKeys.cryptoSettings),
           let settings = try? JSONDecoder().decode(CryptoSettings.self, from: data),
           settings.problem() == nil {
            fields = PushDecryptor.applying(userInfo: fields, settings: settings)
        }
        let named = NotificationSoundChoice.payloadName(in: fields)
        guard case let .preset(name) = NotificationSoundChoice.choose(payloadSound: named, savedPreset: saved) else {
            return false
        }
        return playPreset(name)
    }

    /// Preview a bundled Bark preset.
    @discardableResult
    static func playPreset(_ name: String) -> Bool {
        guard SoundLibrary.presetNames.contains(name),
              let url = Bundle.main.url(forResource: name, withExtension: "caf") else {
            return false
        }
        return start(url)
    }

    /// Preview a file the user added. Stops any preview already playing.
    @discardableResult
    static func playFile(_ url: URL) -> Bool {
        start(url)
    }

    private static func start(_ url: URL) -> Bool {
        current?.stop()
        current = nil
        guard let sound = NSSound(contentsOf: url, byReference: true) else {
            return false
        }
        current = sound
        sound.play()
        return true
    }
}
