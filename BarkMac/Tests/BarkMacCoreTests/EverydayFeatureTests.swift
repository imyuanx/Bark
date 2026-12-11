import XCTest
@testable import BarkMacCore

final class EverydayFeatureTests: XCTestCase {
    func testEachServerKeepsItsOwnKey() {
        var map = ServerKeyBook.adoptingLegacy("yuanx-key", into: [:])
        XCTAssertEqual(ServerKeyBook.key(for: "bark.yuanx.me", in: map), "yuanx-key")
        XCTAssertEqual(ServerKeyBook.key(for: "https://bark.yuanx.me/", in: map), "yuanx-key")
        map = ServerKeyBook.storing("other-key", for: "https://bark.example", in: map)
        XCTAssertEqual(ServerKeyBook.key(for: "https://bark.yuanx.me", in: map), "yuanx-key")
        XCTAssertEqual(ServerKeyBook.key(for: "https://bark.example", in: map), "other-key")
        XCTAssertNil(ServerKeyBook.key(for: "https://api.day.app", in: map))
        let removed = SavedServers.removing("https://bark.yuanx.me", from: [
            "https://bark.yuanx.me",
            "https://bark.example"
        ])
        XCTAssertEqual(removed, ["https://bark.example"])
        XCTAssertEqual(ServerKeyBook.key(for: ServerKeyBook.compatibleAddress, in: map), "yuanx-key")
        map = ServerKeyBook.storing("yuanx-new", for: "https://bark.yuanx.me", in: map)
        XCTAssertEqual(ServerKeyBook.key(for: "https://bark.example", in: map), "other-key")
        XCTAssertEqual(ServerKeyBook.key(for: "https://bark.yuanx.me", in: map), "yuanx-new")
        XCTAssertEqual(
            ServerKeyBook.adoptingLegacy("ignored", into: map)["https://bark.yuanx.me"],
            "yuanx-new"
        )
    }

    func testArchiveFlagOverridesTheSwitch() {
        XCTAssertTrue(ArchivePolicy.shouldStore(preferenceOn: true, payloadFlag: nil))
        XCTAssertFalse(ArchivePolicy.shouldStore(preferenceOn: false, payloadFlag: nil))
        XCTAssertTrue(ArchivePolicy.shouldStore(preferenceOn: false, payloadFlag: "1"))
        XCTAssertFalse(ArchivePolicy.shouldStore(preferenceOn: true, payloadFlag: "0"))
        XCTAssertTrue(ArchivePolicy.defaultOn)
    }

    func testSavedServersStayUniqueAndRecent() {
        var list = SavedServers.adding("https://bark.example", to: [])
        list = SavedServers.adding("https://api.day.app", to: list)
        list = SavedServers.adding("https://bark.example", to: list)
        XCTAssertEqual(list, ["https://bark.example", "https://api.day.app"])
        XCTAssertEqual(SavedServers.removing("https://api.day.app", from: list), ["https://bark.example"])
        XCTAssertEqual(SavedServers.adding("   ", to: list), list)
    }

    func testCryptoSettingsCheckKeyAndIVLengths() {
        var settings = CryptoSettings(algorithm: "AES256", mode: "GCM", padding: "pkcs7", key: "short", iv: "123456789012")
        XCTAssertEqual(settings.problem(), .keyLength(32))
        settings.key = String(repeating: "k", count: 32)
        XCTAssertNil(settings.problem())
        settings.iv = "short"
        XCTAssertEqual(settings.problem(), .ivLength(12))
        settings.mode = "ECB"
        settings.iv = ""
        XCTAssertNil(settings.problem())
        settings.mode = "nope"
        XCTAssertEqual(settings.problem(), .mode)
    }

    func testHistoryExportRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bark-export-\(UUID().uuidString).json")
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        let store = ReceivedHistoryStore(fileURL: url)
        let notice = try XCTUnwrap(ReceivedNoticeDraft.make(
            userInfo: [:],
            requestIdentifier: nil,
            contentTitle: "导出",
            contentSubtitle: "",
            contentBody: "正文",
            receivedAt: Date(timeIntervalSince1970: 20)
        ))
        XCTAssertTrue(store.record(notice))
        let data = try XCTUnwrap(store.exportData())
        let copy = url.appendingPathExtension("copy")
        let other = ReceivedHistoryStore(fileURL: copy)
        addTeardownBlock { try? FileManager.default.removeItem(at: copy) }
        XCTAssertEqual(other.importData(Data("nope".utf8)), nil)
        XCTAssertEqual(other.importData(data), 1)
        XCTAssertEqual(other.importData(data), 0)
        XCTAssertEqual(other.snapshot().map(\.title), ["导出"])
    }

    func testSoundNamesRejectPathsAndWrongTypes() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("bark-sounds-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        let source = root.appendingPathComponent("bell.caf")
        try Data("caf".utf8).write(to: source)
        let library = root.appendingPathComponent("Library", isDirectory: true)
        XCTAssertEqual(try SoundLibrary.install(from: source, into: library), "bell.caf")
        XCTAssertEqual(SoundLibrary.names(in: library), ["bell.caf"])
        XCTAssertEqual(SoundLibrary.fileName(forPayloadSound: "bell"), "bell.caf")
        XCTAssertNil(SoundLibrary.fileName(forPayloadSound: "../bell"))
        XCTAssertNotNil(SoundLibrary.existingFile(named: "bell", in: library))
        SoundLibrary.remove(name: "bell.caf", from: library)
        XCTAssertTrue(SoundLibrary.names(in: library).isEmpty)
        let text = root.appendingPathComponent("note.txt")
        try Data("x".utf8).write(to: text)
        XCTAssertThrowsError(try SoundLibrary.install(from: text, into: library))
        XCTAssertEqual(SoundLibrary.presetNames.count, 32)
        XCTAssertEqual(SoundLibrary.presetNames, SoundLibrary.presetNames.sorted())
        XCTAssertTrue(SoundLibrary.presetNames.contains("alarm"))
        XCTAssertTrue(SoundLibrary.presetNames.contains("bell"))
        XCTAssertTrue(SoundLibrary.presetNames.contains("silence"))
    }

    func testSavedPresetIsUsedOnlyWhenThePushNamesNoSound() throws {
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: nil, savedPreset: "bell"), .preset("bell"))
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: "  ", savedPreset: "bell"), .preset("bell"))
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: "default", savedPreset: "alarm"), .preset("alarm"))
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: "custom", savedPreset: "bell"), .payload("custom"))
        XCTAssertEqual(
            NotificationSoundChoice.payloadName(in: ["aps": ["sound": ["name": "horn.caf"]]]),
            "horn.caf"
        )
        XCTAssertEqual(
            NotificationSoundChoice.choose(
                payloadSound: NotificationSoundChoice.payloadName(in: ["aps": ["sound": "chime"]]),
                savedPreset: "bell"
            ),
            .payload("chime")
        )
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: nil, savedPreset: "not-a-preset"), .system)
        XCTAssertEqual(NotificationSoundChoice.choose(payloadSound: nil, savedPreset: nil), .system)
        let previous = #"{"archiveReceived":false}"#
        let decoded = try JSONDecoder().decode(SharedSettingsFile.self, from: Data(previous.utf8))
        XCTAssertFalse(decoded.archiveReceived)
        XCTAssertNil(decoded.notificationSound)
        let encoded = try JSONDecoder().decode(
            SharedSettingsFile.self,
            from: JSONEncoder().encode(SharedSettingsFile(archiveReceived: true, crypto: nil, notificationSound: "chime"))
        )
        XCTAssertEqual(encoded.notificationSound, "chime")
    }
}
