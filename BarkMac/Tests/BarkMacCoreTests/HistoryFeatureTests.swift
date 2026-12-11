import XCTest
@testable import BarkMacCore

final class HistoryFeatureTests: XCTestCase {
    func testOnlyWebLinksAreStored() {
        let https = ReceivedNoticeDraft.make(
            userInfo: delivered(url: "https://example.com/a"),
            requestIdentifier: nil,
            contentTitle: "标题",
            contentSubtitle: "",
            contentBody: "正文",
            receivedAt: Date(timeIntervalSince1970: 10)
        )
        XCTAssertEqual(https?.url, "https://example.com/a")

        let http = NoticeLink.openableURL(from: "http://example.com")
        XCTAssertEqual(http?.absoluteString, "http://example.com")

        for blocked in ["javascript:alert(1)", "file:///tmp/x", "barkmac://messages", "https://", "  ", nil] {
            XCTAssertNil(NoticeLink.openableURL(from: blocked), blocked ?? "nil")
        }
        let dropped = ReceivedNoticeDraft.make(
            userInfo: delivered(url: "file:///etc/passwd"),
            requestIdentifier: nil,
            contentTitle: "标题",
            contentSubtitle: "",
            contentBody: "正文",
            receivedAt: Date(timeIntervalSince1970: 11)
        )
        XCTAssertNil(dropped?.url)
    }

    func testSharedContainerWinsAndLegacyFileIsCopiedOnce() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("bark-location-\(UUID().uuidString)", isDirectory: true)
        let support = root.appendingPathComponent("Application Support", isDirectory: true)
        let group = root.appendingPathComponent("Group", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }

        let legacy = HistoryLocation.fileURL(groupContainer: nil, applicationSupportDirectory: support)
        try Data("{\"version\":1,\"items\":[]}".utf8).write(to: legacy)
        let shared = HistoryLocation.fileURL(groupContainer: group, applicationSupportDirectory: support)
        XCTAssertNotEqual(legacy, shared)
        XCTAssertTrue(HistoryLocation.migrateIfNeeded(from: legacy, to: shared))
        XCTAssertTrue(FileManager.default.fileExists(atPath: shared.path))
        XCTAssertFalse(HistoryLocation.migrateIfNeeded(from: legacy, to: shared))
        try Data("newer".utf8).write(to: shared)
        XCTAssertFalse(HistoryLocation.migrateIfNeeded(from: legacy, to: shared))
        XCTAssertEqual(try Data(contentsOf: shared), Data("newer".utf8))

        XCTAssertEqual(
            HistoryLocation.fileURL(groupContainer: nil, applicationSupportDirectory: support),
            legacy
        )
        XCTAssertEqual(HistoryLocation.groupIdentifier(in: Bundle(for: HistoryFeatureTests.self)), HistoryLocation.fallbackGroupIdentifier)
    }

    private func delivered(url: String) -> [String: Any] {
        var userInfo: [String: Any] = [:]
        userInfo["url"] = url
        return userInfo
    }
}
