import Combine
import Foundation

final class AppModel: ObservableObject {
    @Published var serverAddress: String
    @Published var addressDraft: String
    @Published var stayResident: Bool
    @Published var showDockIcon: Bool
    @Published var permissionText: String
    @Published var statusNote: String
    @Published var addressError: String?
    /// Short status while a compatible server is fetching this Mac's push link.
    @Published var linkNote: String = ""
    @Published var userEnabledBackend: Bool
    @Published var backendMarkedCompatible: Bool
    @Published var userEnabledAPNs: Bool
    @Published var signingAcknowledged: Bool
    @Published var apnsStage: APNsTokenStage
    @Published var backendStage: BackendStage
    @Published var savedServers: [String]
    /// Device key for each saved server address. Not a single shared slot.
    @Published private(set) var serverKeys: [String: String]
    @Published var archiveReceived: Bool
    @Published var crypto = CryptoSettings(algorithm: "AES256", mode: "CBC", padding: "pkcs7", key: "", iv: "")
    @Published var cryptoNote: String?
    @Published private(set) var deviceTokenPreview = ""
    @Published private(set) var soundNames: [String] = []
    /// Bundled preset chosen as this Mac's notification sound. Empty uses the system sound.
    @Published var notificationSound: String = ""
    private var deviceToken: String?

    var onPreferencesChanged: (() -> Void)?

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let address = defaults.string(forKey: AppStorageKeys.serverAddress) ?? ""
        serverAddress = address
        addressDraft = address
        stayResident = Self.storedBool(
            defaults,
            key: AppStorageKeys.stayResident,
            defaultValue: WindowPolicy.defaultStayResidentAfterLastWindowClosed
        )
        showDockIcon = Self.storedBool(
            defaults,
            key: AppStorageKeys.showDockIcon,
            defaultValue: WindowPolicy.defaultShowDockIcon
        )
        permissionText = "正在读取"
        statusNote = ""
        addressError = nil
        userEnabledBackend = Self.storedBool(
            defaults, key: AppStorageKeys.userEnabledBackend, defaultValue: false
        )
        backendMarkedCompatible = Self.storedBool(
            defaults, key: AppStorageKeys.backendMarkedCompatible, defaultValue: false
        )
        userEnabledAPNs = Self.storedBool(
            defaults, key: AppStorageKeys.userEnabledAPNs, defaultValue: false
        )
        signingAcknowledged = Self.storedBool(
            defaults, key: AppStorageKeys.signingAcknowledged, defaultValue: false
        )
        apnsStage = .notRequested
        backendStage = .notRequested
        savedServers = Self.storedServers(defaults)
        serverKeys = ServerKeyBook.adoptingLegacy(
            defaults.string(forKey: KeyIsolation.independentKeyDefaultsKey),
            into: Self.storedKeyMap(defaults)
        )
        archiveReceived = Self.storedBool(
            defaults, key: AppStorageKeys.archiveReceived, defaultValue: ArchivePolicy.defaultOn
        )
        if let stored = Self.storedCrypto(defaults) {
            crypto = stored
            cryptoNote = stored.message()
        }
        deviceToken = nil
        if !serverAddress.isEmpty {
            savedServers = SavedServers.adding(serverAddress, to: savedServers)
            persistServers()
        }
        persistServerKeys()
        let storedSound = defaults.string(forKey: AppStorageKeys.notificationSound) ?? ""
        notificationSound = SoundLibrary.presetNames.contains(storedSound) ? storedSound : ""
        refreshSounds()
        mirrorSharedSettings()
    }

    /// Selects a bundled preset, or clears it when `name` is already selected or not a preset.
    func setNotificationSound(_ name: String) {
        let next = (name == notificationSound || !SoundLibrary.presetNames.contains(name)) ? "" : name
        notificationSound = next
        defaults.set(next, forKey: AppStorageKeys.notificationSound)
        mirrorSharedSettings()
    }

    /// Reads only this app's own key slot. Legacy iOS keys are never consulted.
    /// Key for the server that is selected now. Other servers keep their own keys.
    var independentKey: String? {
        ServerKeyBook.key(for: serverAddress, in: serverKeys)
    }

    var stages: DeliveryStages {
        DeliveryStages(
            permissionName: permissionText,
            apns: apnsStage,
            backend: backendStage,
            delivery: .notObserved
        )
    }

    var registrationInput: RegistrationGate.Input {
        RegistrationGate.Input(
            serverAddress: serverAddress,
            userEnabled: userEnabledBackend,
            backendMarkedCompatible: backendMarkedCompatible,
            macKey: independentKey,
            deviceToken: deviceToken
        )
    }

    var registration: RegistrationDecision {
        RegistrationPolicy.decision(forAddress: serverAddress)
    }

    func saveDraft() {
        switch AddressDraft.evaluate(addressDraft) {
        case .cleared:
            serverAddress = ""
            addressDraft = ""
            defaults.set("", forKey: AppStorageKeys.serverAddress)
            addressError = nil
        case let .saved(value):
            serverAddress = value
            addressDraft = value
            defaults.set(value, forKey: AppStorageKeys.serverAddress)
            savedServers = SavedServers.adding(value, to: savedServers)
            persistServers()
            addressError = nil
        case let .rejected(message):
            addressError = message
        }
        continueCompatibleRegistrationIfReady()
    }

    func selectServer(_ address: String) {
        addressDraft = address
        saveDraft()
    }

    func removeServer(_ address: String) {
        savedServers = SavedServers.removing(address, from: savedServers)
        persistServers()
        if serverAddress == address {
            addressDraft = ""
            saveDraft()
        }
    }

    func setArchiveReceived(_ value: Bool) {
        archiveReceived = value
        defaults.set(value, forKey: AppStorageKeys.archiveReceived)
        mirrorSharedSettings()
    }

    func saveCrypto() {
        cryptoNote = crypto.message()
        guard crypto.problem() == nil else { return }
        if let data = try? JSONEncoder().encode(crypto) {
            defaults.set(data, forKey: AppStorageKeys.cryptoSettings)
        }
        mirrorSharedSettings()
        cryptoNote = nil
    }

    func copyableDeviceToken() -> String? {
        let trimmed = deviceToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    func installSound(from url: URL) {
        guard let name = try? SoundLibrary.install(from: url, into: soundsDirectory()) else {
            return
        }
        _ = name
        refreshSounds()
    }

    func removeSound(_ name: String) {
        SoundLibrary.remove(name: name, from: soundsDirectory())
        refreshSounds()
    }

    func soundsDirectory() -> URL {
        let container = HistoryLocation.resolvedFileURL().deletingLastPathComponent()
        return container.appendingPathComponent("Library/Sounds", isDirectory: true)
    }

    /// Requests a token and registers only for the approved self-hosted server,
    /// and only after notification permission is already granted.
    func continueCompatibleRegistrationIfReady() {
        guard permissionText == "已允许" else { return }
        guard RegistrationPolicy.isCompatibleSelfHosted(serverAddress) else { return }
        let token = deviceToken?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if token.isEmpty {
            guard apnsStage != .requested else { return }
            guard APNsTokenClient.requestForCompatibleHost(serverAddress) else { return }
            apnsStage = .requested
            linkNote = "正在获取推送链接"
            return
        }
        if case .waiting = backendStage { return }
        linkNote = "正在获取推送链接"
        runBackendRegistration()
    }

    func setStayResident(_ value: Bool) {
        stayResident = value
        defaults.set(value, forKey: AppStorageKeys.stayResident)
        onPreferencesChanged?()
    }

    func setShowDock(_ value: Bool) {
        showDockIcon = value
        defaults.set(value, forKey: AppStorageKeys.showDockIcon)
        onPreferencesChanged?()
    }

    /// Restores the Dock icon without re-entering the preference callback.
    func setUserEnabledBackend(_ value: Bool) {
        userEnabledBackend = value
        defaults.set(value, forKey: AppStorageKeys.userEnabledBackend)
        if !value, case .blocked = backendStage {
            backendStage = .notRequested
        }
    }

    func setBackendMarkedCompatible(_ value: Bool) {
        backendMarkedCompatible = value
        defaults.set(value, forKey: AppStorageKeys.backendMarkedCompatible)
    }

    func setUserEnabledAPNs(_ value: Bool) {
        userEnabledAPNs = value
        defaults.set(value, forKey: AppStorageKeys.userEnabledAPNs)
        if !value {
            apnsStage = .notRequested
        }
    }

    func setSigningAcknowledged(_ value: Bool) {
        signingAcknowledged = value
        defaults.set(value, forKey: AppStorageKeys.signingAcknowledged)
    }

    /// Explicit only. Launch does not call this.
    func requestAPNsToken() {
        let outcome = APNsTokenClient.requestIfAllowed(
            userEnabled: userEnabledAPNs,
            signingAcknowledged: signingAcknowledged
        )
        switch outcome {
        case .notRequested:
            apnsStage = .notRequested
        case .blockedUnsigned:
            apnsStage = .blockedUnsigned
        case .allowed:
            apnsStage = .requested
        }
    }

    func noteAPNsToken(_ token: String) {
        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }
        rememberToken(trimmed)
        apnsStage = .receivedHidden
        continueCompatibleRegistrationIfReady()
    }

    func noteAPNsFailure() {
        rememberToken(nil)
        apnsStage = .failed("系统没有返回 token。后端注册没有发送。")
    }

    /// Explicit only. Sends only when RegistrationGate allows it.
    func runBackendRegistration() {
        let registeredAddress = serverAddress
        let outcome = RegistrationAttempt.perform(registrationInput) { request in
            self.backendStage = .waiting
            LiveBarkRegisterTransport.send(request) { result in
                DispatchQueue.main.async {
                    self.finishRegistration(result, for: registeredAddress)
                }
            }
        }
        if case .allowed = outcome {
            return
        }
        backendStage = .blocked(RegistrationGate.blockReason(outcome))
    }

    private func finishRegistration(_ result: Result<Data, Error>, for registeredAddress: String) {
        switch result {
        case let .success(data):
            guard let key = RegistrationResponse.macKey(from: data, legacyValues: []) else {
                backendStage = .failed("响应里没有可用的新 Mac key。没有写入任何 key。")
                linkNote = "没能拿到推送链接"
                return
            }
            serverKeys = ServerKeyBook.storing(key, for: registeredAddress, in: serverKeys)
            persistServerKeys()
            if RegistrationPolicy.isCompatibleSelfHosted(registeredAddress) {
                defaults.set(key, forKey: KeyIsolation.independentKeyDefaultsKey)
            }
            backendStage = .accepted
            if ServerKeyBook.canonical(serverAddress) == ServerKeyBook.canonical(registeredAddress) {
                linkNote = ""
            }
        case .failure:
            backendStage = .failed("没能拿到推送链接。")
            if ServerKeyBook.canonical(serverAddress) == ServerKeyBook.canonical(registeredAddress) {
                linkNote = "没能拿到推送链接"
            }
        }
    }

    func revertDockIconVisible(note: String) {
        statusNote = note
        guard !showDockIcon else {
            return
        }
        showDockIcon = true
        defaults.set(true, forKey: AppStorageKeys.showDockIcon)
    }

    private func persistServers() {
        if let data = try? JSONEncoder().encode(savedServers) {
            defaults.set(data, forKey: AppStorageKeys.savedServers)
        }
    }

    private func persistServerKeys() {
        if let data = try? JSONEncoder().encode(serverKeys) {
            defaults.set(data, forKey: AppStorageKeys.serverKeys)
        }
    }

    func mirrorSharedSettings() {
        let file = SharedSettingsFile(
            archiveReceived: archiveReceived,
            crypto: crypto.problem() == nil ? crypto : nil,
            notificationSound: notificationSound.isEmpty ? nil : notificationSound
        )
        guard let data = try? JSONEncoder().encode(file) else { return }
        let directory = HistoryLocation.resolvedFileURL().deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: directory.appendingPathComponent("shared-settings.json"), options: .atomic)
    }

    private func refreshSounds() {
        soundNames = SoundLibrary.names(in: soundsDirectory())
    }

    private func rememberToken(_ token: String?) {
        let trimmed = token?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        deviceToken = trimmed.isEmpty ? nil : trimmed
        guard let deviceToken, deviceToken.count > 8 else {
            deviceTokenPreview = ""
            return
        }
        deviceTokenPreview = "\(deviceToken.prefix(4))…\(deviceToken.suffix(4))"
    }

    private static func storedKeyMap(_ defaults: UserDefaults) -> [String: String] {
        guard let data = defaults.data(forKey: AppStorageKeys.serverKeys),
              let map = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return map
    }

    private static func storedServers(_ defaults: UserDefaults) -> [String] {
        guard let data = defaults.data(forKey: AppStorageKeys.savedServers),
              let list = try? JSONDecoder().decode([String].self, from: data) else {
            return []
        }
        return list
    }

    private static func storedCrypto(_ defaults: UserDefaults) -> CryptoSettings? {
        guard let data = defaults.data(forKey: AppStorageKeys.cryptoSettings) else { return nil }
        return try? JSONDecoder().decode(CryptoSettings.self, from: data)
    }

    private static func storedBool(_ defaults: UserDefaults, key: String, defaultValue: Bool) -> Bool {
        guard defaults.object(forKey: key) != nil else {
            return defaultValue
        }
        return defaults.bool(forKey: key)
    }
}
