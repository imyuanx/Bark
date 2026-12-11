import XCTest
@testable import BarkMacCore

final class ReceivedHistoryTests: XCTestCase {
    func testVisibleTextComesFromTheDeliveredPayload() {
        let notice = make(
            title: "构建完成",
            body: "第 12 号",
            group: " ci ",
            payloadID: "push-1",
            at: 100
        )
        XCTAssertEqual(notice?.title, "构建完成")
        XCTAssertEqual(notice?.body, "第 12 号")
        XCTAssertEqual(notice?.group, "ci")
        XCTAssertEqual(notice?.id, "bark:push-1")

        let stringAlert = ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(alert: "只有正文"),
            requestIdentifier: nil,
            contentTitle: "",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: 1)
        )
        XCTAssertEqual(stringAlert?.body, "只有正文")
        XCTAssertEqual(stringAlert?.title, "")

        let topLevel = ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(fields: ["title": "顶层", "body": "正文", "group": "home"]),
            requestIdentifier: nil,
            contentTitle: "   ",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: 2)
        )
        XCTAssertEqual(topLevel?.title, "顶层")
        XCTAssertEqual(topLevel?.body, "正文")
        XCTAssertEqual(topLevel?.group, "home")
    }

    func testDisplayedContentFillsAndOverridesPayloadText() {
        let shown = ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(alert: alertFields(["title": "载荷", "body": "旧"]), group: "ops"),
            requestIdentifier: "apple-1",
            contentTitle: "已显示",
            contentSubtitle: "",
            contentBody: "新正文",
            receivedAt: Date(timeIntervalSince1970: 5)
        )
        XCTAssertEqual(shown?.title, "已显示")
        XCTAssertEqual(shown?.body, "新正文")
        XCTAssertEqual(shown?.group, "ops")
        XCTAssertEqual(shown?.id, "req:apple-1")
        XCTAssertEqual(shown?.requestIdentifier, "apple-1")

        let contentOnly = ReceivedNoticeDraft.make(
            userInfo: [:],
            requestIdentifier: "apple-2",
            contentTitle: "",
            contentSubtitle: "副标题",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: 6)
        )
        XCTAssertEqual(contentOnly?.subtitle, "副标题")
        XCTAssertEqual(contentOnly?.id, "req:apple-2")
    }

    func testSilentPushesAreNotStored() {
        var silent: [String: Any] = [:]
        silent["badge"] = 1
        silent["content-available"] = 1
        var silentInfo: [String: Any] = [:]
        silentInfo["aps"] = silent
        XCTAssertNil(ReceivedNoticeDraft.make(
            userInfo: silentInfo,
            requestIdentifier: "silent",
            contentTitle: "  ",
            contentSubtitle: "",
            contentBody: "\n",
            receivedAt: Date(timeIntervalSince1970: 1)
        ))
        XCTAssertNil(ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(group: "only-group"),
            requestIdentifier: nil,
            contentTitle: "",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: 1)
        ))
    }

    func testNormalizeReadsNestedAlert() {
        var aps: [String: Any] = [:]
        aps["alert"] = alertFields(["title": "Hi", "body": "There"])
        var raw: [AnyHashable: Any] = [:]
        raw["aps"] = aps
        raw["group"] = "home"
        let notice = ReceivedNoticeDraft.make(
            userInfo: ReceivedUserInfo.normalize(raw),
            requestIdentifier: nil,
            contentTitle: "",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: 8)
        )
        XCTAssertEqual(notice?.title, "Hi")
        XCTAssertEqual(notice?.body, "There")
        XCTAssertEqual(notice?.group, "home")
    }

    func testNewestFirstPersistsDeletesAndClears() throws {
        let url = try temporaryFile()
        let store = ReceivedHistoryStore(fileURL: url)
        let older = try XCTUnwrap(make(title: "旧", body: "a", at: 10))
        let newer = try XCTUnwrap(make(title: "新", body: "b", at: 20))
        XCTAssertTrue(store.record(older))
        XCTAssertTrue(store.record(newer))
        XCTAssertEqual(store.snapshot().map(\.title), ["新", "旧"])

        let reloaded = ReceivedHistoryStore(fileURL: url)
        XCTAssertEqual(reloaded.snapshot().map(\.title), ["新", "旧"])
        XCTAssertEqual(reloaded.snapshot().map(\.body), ["b", "a"])
        XCTAssertEqual(reloaded.snapshot().first?.receivedAt.timeIntervalSince1970 ?? 0, 20, accuracy: 0.001)

        store.delete(id: newer.id)
        XCTAssertEqual(store.snapshot().map(\.title), ["旧"])
        store.delete(id: "missing")
        XCTAssertEqual(store.snapshot().count, 1)
        let extra = try XCTUnwrap(make(title: "多", body: "c", at: 30))
        let extraAgain = try XCTUnwrap(make(title: "选", body: "d", at: 40))
        XCTAssertTrue(store.record(extra))
        XCTAssertTrue(store.record(extraAgain))
        store.delete(ids: [extra.id, extraAgain.id, "missing"])
        XCTAssertEqual(store.snapshot().map(\.title), ["旧"])
        store.clear()
        XCTAssertTrue(store.snapshot().isEmpty)
        XCTAssertTrue(ReceivedHistoryStore(fileURL: url).snapshot().isEmpty)
        store.clear()
        XCTAssertTrue(store.snapshot().isEmpty)
    }

    func testSamePayloadIDUpdatesInPlace() throws {
        let store = ReceivedHistoryStore(fileURL: try temporaryFile())
        let first = try XCTUnwrap(make(title: "标题", body: "旧正文", group: "dev", payloadID: "same", at: 100))
        let second = try XCTUnwrap(make(title: "标题", body: "新正文", group: "dev", payloadID: "same", at: 400))
        XCTAssertTrue(store.record(first))
        XCTAssertTrue(store.record(second))
        XCTAssertEqual(store.snapshot().count, 1)
        XCTAssertEqual(store.snapshot().first?.body, "新正文")
        XCTAssertEqual(store.snapshot().first?.receivedAt.timeIntervalSince1970 ?? 0, 400, accuracy: 0.001)
        XCTAssertFalse(store.record(second))
    }

    func testDistinctPayloadIDsStaySeparate() throws {
        let store = ReceivedHistoryStore(fileURL: try temporaryFile())
        let first = try XCTUnwrap(make(title: "同样", body: "同样", payloadID: "a", at: 100))
        let second = try XCTUnwrap(make(title: "同样", body: "同样", payloadID: "b", at: 101))
        XCTAssertTrue(store.record(first))
        XCTAssertTrue(store.record(second))
        XCTAssertEqual(store.snapshot().count, 2)
    }

    func testDoubleCallbackCollapsesAndDistantRepeatsStay() throws {
        let store = ReceivedHistoryStore(fileURL: try temporaryFile())
        let remote = try XCTUnwrap(make(title: "构建完成", body: "正文", group: "ci", at: 100))
        let shown = try XCTUnwrap(ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(alert: alertFields(["title": "构建完成", "body": "正文"]), group: "ci"),
            requestIdentifier: "apple-id",
            contentTitle: "构建完成",
            contentSubtitle: "",
            contentBody: "正文",
            receivedAt: Date(timeIntervalSince1970: 102)
        ))
        XCTAssertTrue(store.record(remote))
        XCTAssertTrue(store.record(shown))
        XCTAssertEqual(store.snapshot().count, 1)
        XCTAssertEqual(store.snapshot().first?.requestIdentifier, "apple-id")

        let later = try XCTUnwrap(make(title: "构建完成", body: "正文", group: "ci", at: 130))
        XCTAssertTrue(store.record(later))
        XCTAssertEqual(store.snapshot().count, 2)

        let otherGroup = try XCTUnwrap(make(title: "构建完成", body: "正文", group: "ops", at: 103))
        XCTAssertTrue(store.record(otherGroup))
        XCTAssertEqual(store.snapshot().count, 3)
    }

    func testDisplayedTextReplacesThePayloadTitleOnTheSameDelivery() throws {
        let store = ReceivedHistoryStore(fileURL: try temporaryFile())
        let remote = try XCTUnwrap(make(title: "载荷", body: "正文", at: 50))
        var shown = remote
        shown.id = "req:apple-id"
        shown.requestIdentifier = "apple-id"
        shown.title = "已显示"
        shown.receivedAt = Date(timeIntervalSince1970: 51)
        XCTAssertTrue(store.record(remote))
        XCTAssertTrue(store.record(shown))
        XCTAssertEqual(store.snapshot().count, 1)
        XCTAssertEqual(store.snapshot().first?.title, "已显示")
        XCTAssertEqual(store.snapshot().first?.requestIdentifier, "apple-id")
    }

    func testCapacityDropsTheOldest() throws {
        let url = try temporaryFile()
        let store = ReceivedHistoryStore(fileURL: url)
        for index in 0..<(ReceivedHistoryStore.capacity + 1) {
            let notice = try XCTUnwrap(make(title: "t\(index)", body: "b\(index)", at: TimeInterval(index * 10)))
            XCTAssertTrue(store.record(notice))
        }
        let items = store.snapshot()
        XCTAssertEqual(items.count, ReceivedHistoryStore.capacity)
        XCTAssertEqual(items.first?.title, "t\(ReceivedHistoryStore.capacity)")
        XCTAssertFalse(items.contains { $0.title == "t0" })
        XCTAssertEqual(ReceivedHistoryStore(fileURL: url).snapshot().count, ReceivedHistoryStore.capacity)
    }

    func testCorruptFileStartsEmptyThenSaves() throws {
        let url = try temporaryFile()
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data("not-json".utf8).write(to: url)
        let store = ReceivedHistoryStore(fileURL: url)
        XCTAssertTrue(store.snapshot().isEmpty)
        XCTAssertTrue(store.record(try XCTUnwrap(make(title: "恢复", body: "ok", group: "g", at: 3))))
        let reloaded = ReceivedHistoryStore(fileURL: url)
        XCTAssertEqual(reloaded.snapshot().map(\.title), ["恢复"])
        XCTAssertEqual(reloaded.snapshot().first?.group, "g")
    }

    private func alertFields(_ pairs: [String: String]) -> [String: Any] {
        var alert: [String: Any] = [:]
        for (key, value) in pairs {
            alert[key] = value
        }
        return alert
    }

    /// Builds `[String: Any]` dictionaries whose nested values stay `[String: Any]`,
    /// so `as? [String: Any]` succeeds. A bare nested literal often does not.
    private func deliveredUserInfo(
        alert: Any? = nil,
        group: String? = nil,
        payloadID: String? = nil,
        fields: [String: Any] = [:]
    ) -> [String: Any] {
        var userInfo = fields
        if let alert {
            var aps: [String: Any] = [:]
            aps["alert"] = alert
            userInfo["aps"] = aps
        }
        if let group {
            userInfo["group"] = group
        }
        if let payloadID {
            userInfo["id"] = payloadID
        }
        return userInfo
    }

    private func make(
        title: String = "",
        body: String = "",
        group: String? = nil,
        payloadID: String? = nil,
        at: TimeInterval
    ) -> ReceivedNotice? {
        var pairs: [String: String] = [:]
        if !title.isEmpty { pairs["title"] = title }
        if !body.isEmpty { pairs["body"] = body }
        let alert: Any? = pairs.isEmpty ? nil : alertFields(pairs)
        return ReceivedNoticeDraft.make(
            userInfo: deliveredUserInfo(alert: alert, group: group, payloadID: payloadID),
            requestIdentifier: nil,
            contentTitle: "",
            contentSubtitle: "",
            contentBody: "",
            receivedAt: Date(timeIntervalSince1970: at)
        )
    }

    private func temporaryFile() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("bark-history-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory.appendingPathComponent("received-notifications.json")
    }

}
