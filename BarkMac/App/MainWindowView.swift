import AppKit
import SwiftUI

struct MainWindowView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var history: ReceivedHistoryModel
    @ObservedObject var tabs: PreferenceTabs
    let requestPermission: () -> Void
    @State private var copied = false
    @State private var addingServer = false
    @State private var newServerAddress = ""
    @State private var addServerError: String?
    @State private var launchAtLogin = false
    @State private var launchNote: String?

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(tabs: tabs)
            Group {
                switch tabs.tab {
                case .notifications:
                    notificationsForm
                case .server:
                    serverForm
                case .settings:
                    settingsForm
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(.top, WindowChrome.topInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(edges: .top)
    }

    private var settingsForm: some View {
        Form {
            Section {
                Toggle(EverydayCopy.showDock, isOn: Binding(
                    get: { model.showDockIcon },
                    set: { model.setShowDock($0) }
                ))
                .macSwitchToggle()
                Toggle(EverydayCopy.archiveReceived, isOn: Binding(
                    get: { model.archiveReceived },
                    set: { model.setArchiveReceived($0) }
                ))
                .macSwitchToggle()
                if #available(macOS 13.0, *) {
                    Toggle(EverydayCopy.launchAtLogin, isOn: Binding(
                        get: { launchAtLogin },
                        set: { updateLaunchAtLogin($0) }
                    ))
                    .macSwitchToggle()
                }
                SettingsExtras(model: model, history: history)
                if let launchNote, !launchNote.isEmpty {
                    Text(launchNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !model.statusNote.isEmpty {
                    Text(model.statusNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .macGroupedForm()
        .onAppear(perform: refreshLaunchAtLogin)
    }

    private func refreshLaunchAtLogin() {
        let status = LoginItemPolicy.current()
        launchAtLogin = status.isOn
        launchNote = status.note
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        launchNote = LoginItemPolicy.setEnabled(enabled)
        launchAtLogin = LoginItemPolicy.current().isOn
    }

    private var notificationsForm: some View {
        Form {
            Section {
                HStack(alignment: .center, spacing: 12) {
                    Text(EverydayCopy.notificationField)
                    Spacer(minLength: 8)
                    notificationControl
                }
            }
        }
        .macGroupedForm()
    }

    @ViewBuilder
    private var notificationControl: some View {
        let title = EverydayCopy.notificationButtonTitle(model.permissionText)
        if model.permissionText == "已允许" {
            Button(title) {}
                .disabled(true)
        } else if model.permissionText == "已拒绝" {
            Button(title, action: openNotificationSettings)
        } else {
            Button(title, action: requestPermission)
                .keyboardShortcut(.defaultAction)
        }
    }

    private var serverForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Button(EverydayCopy.addServer) {
                    newServerAddress = ""
                    addServerError = nil
                    addingServer = true
                }
                if model.savedServers.isEmpty {
                    Text(EverydayCopy.noServers)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    serverCard {
                        ForEach(Array(model.savedServers.enumerated()), id: \.element) { index, address in
                            if index > 0 {
                                Divider()
                            }
                            serverRow(address)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 4)
            .padding(.bottom, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .sheet(isPresented: $addingServer, onDismiss: cancelAddServer) {
            addServerDialog
        }
    }

    private var addServerDialog: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(EverydayCopy.addServer)
                .font(.headline)
            TextField("", text: $newServerAddress, prompt: Text(EverydayCopy.addressPlaceholder))
                .textFieldStyle(.roundedBorder)
                .onSubmit(commitNewServer)
            if let addServerError {
                Text(addServerError)
                    .font(.callout)
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let notice = EverydayCopy.serverNotice(for: newServerAddress) {
                Text(notice)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(EverydayCopy.cancel, action: { addingServer = false })
                    .keyboardShortcut(.cancelAction)
                Button(EverydayCopy.addServer, action: commitNewServer)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func serverRow(_ address: String) -> some View {
        let inUse = address == model.serverAddress
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(address)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if inUse {
                    Text(EverydayCopy.inUse)
                        .font(.system(size: NSFont.smallSystemFontSize, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.16), in: Capsule())
                } else {
                    Button(EverydayCopy.useServer) {
                        model.selectServer(address)
                    }
                }
                Button(EverydayCopy.removeServer) {
                    removeSavedServer(address)
                }
            }
            if inUse {
                Text(EverydayCopy.activePushLink)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                linkLine
                if let notice = EverydayCopy.serverNotice(for: address) {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func serverCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(nsColor: .controlBackgroundColor),
            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
        )
    }

    @ViewBuilder
    private var linkLine: some View {
        if let url = pushURL {
            VStack(alignment: .leading, spacing: 8) {
                Text(url)
                    .font(.system(.body, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(copied ? EverydayCopy.copied : EverydayCopy.copyLink) {
                    copy(url)
                }
            }
        } else if model.independentKey != nil {
            Text(EverydayCopy.keyNeedsServer)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text(EverydayCopy.noKey)
                    .foregroundStyle(.secondary)
                if !model.linkNote.isEmpty {
                    Text(model.linkNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var pushURL: String? {
        PushLink.copyableURL(baseAddress: model.serverAddress, independentKey: model.independentKey)
    }

    /// Adds a new address and switches to it. An empty field does not clear the server in use.
    private func commitNewServer() {
        switch AddressDraft.evaluate(newServerAddress) {
        case .cleared:
            addServerError = "请填写主机名，或完整的 http / https 地址。"
            return
        case let .rejected(message):
            addServerError = message
            return
        case .saved:
            break
        }
        let previous = model.addressDraft
        model.addressDraft = newServerAddress
        model.saveDraft()
        if let error = model.addressError {
            model.addressDraft = previous
            model.addressError = nil
            addServerError = error
            return
        }
        newServerAddress = ""
        addServerError = nil
        addingServer = false
    }

    /// Escape and 取消 dismiss the sheet. `onDismiss` also runs after a successful add, which only clears the draft.
    private func cancelAddServer() {
        newServerAddress = ""
        addServerError = nil
    }

    private func removeSavedServer(_ address: String) {
        guard address == model.serverAddress else {
            model.removeServer(address)
            return
        }
        let alert = NSAlert()
        alert.messageText = EverydayCopy.removeActiveServer
        alert.informativeText = EverydayCopy.removeActiveServerNote
        alert.alertStyle = .warning
        alert.addButton(withTitle: EverydayCopy.cancel)
        alert.addButton(withTitle: EverydayCopy.removeServer)
        let remove = { self.model.removeServer(address) }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: window) { response in
                guard response == .alertSecondButtonReturn else { return }
                remove()
            }
        } else if alert.runModal() == .alertSecondButtonReturn {
            remove()
        }
    }

    private func copy(_ url: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(url, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            copied = false
        }
    }

    private func openNotificationSettings() {
        let raw: String
        if #available(macOS 13.0, *) {
            raw = "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        } else {
            raw = "x-apple.systempreferences:com.apple.preference.notifications"
        }
        guard let url = URL(string: raw) else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}

struct MessageListView: View {
    @ObservedObject var history: ReceivedHistoryModel
    @State private var selectedID: String?
    /// Command-click toggles a row. Shift-click extends from `rangeAnchor`. A plain click opens the detail.
    @State private var markedIDs: Set<String> = []
    @State private var rangeAnchor: String?
    @State private var copyNote: String?
    @State private var copyNoteToken = 0

    private var selected: ReceivedNotice? {
        guard let selectedID else { return nil }
        return history.items.first { $0.id == selectedID }
    }

    private var markedNotices: [ReceivedNotice] {
        history.items.filter { markedIDs.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
        Group {
            if let item = selected {
                messageDetail(item)
            } else if history.items.isEmpty {
                Text(EverydayCopy.noMessages)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                messageList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        if selected == nil, !markedNotices.isEmpty {
            selectionBar
        }
        }
        .onExitCommand(perform: selectedID == nil && !markedIDs.isEmpty ? { clearMarks() } : nil)
        .padding(.top, WindowChrome.topInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .bottom) {
            if copyNote != nil {
                CopyToast()
                    .padding(.bottom, 28)
                    .transition(.opacity)
                    .allowsHitTesting(false)
            }
        }
        .onAppear { history.importDelivered() }
    }

    private var messageList: some View {
        List {
            ForEach(history.items) { item in
                ZStack(alignment: .leading) {
                    RowClicker(
                        onLeft: { flags in openOrMark(item, flags: flags) },
                        menuItems: { menuItems(for: item) }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    messageRow(item)
                        .allowsHitTesting(false)
                }
                .listRowBackground(rowBackground(item))
            }
        }
        .listStyle(.inset)
        .modifier(ListTopMargin())
        .background(EmptyListClick(onEmpty: clearMarks))
    }

    /// One short capsule. Glass is a background only, so it cannot take the clicks or grow over the list.
    private var selectionBar: some View {
        HStack(spacing: 0) {
            BarTextButton(title: EverydayCopy.cancel, action: clearMarks)
            if markedNotices.count > 1 {
                selectionDivider
                BarTextButton(title: EverydayCopy.deleteNotice, red: true, action: confirmDeleteMarked)
                selectionDivider
                BarTextButton(title: EverydayCopy.copyText, action: copyMarked)
            }
        }
        .padding(.horizontal, 4)
        .frame(height: 32)
        .fixedSize(horizontal: true, vertical: true)
        .background {
            CapsuleFill()
                .allowsHitTesting(false)
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
    }

    private var selectionDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.18))
            .frame(width: 1, height: 14)
            .padding(.horizontal, 2)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private func rowBackground(_ item: ReceivedNotice) -> some View {
        if markedIDs.contains(item.id) {
            Color.accentColor.opacity(0.22)
        } else {
            Color.clear
        }
    }

    private func messageRow(_ item: ReceivedNotice) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(heading(item))
                    .font(.headline)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(rowTime(item.receivedAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !collapsedPreview(item).isEmpty {
                Text(collapsedPreview(item))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func messageDetail(_ item: ReceivedNotice) -> some View {
        VStack(spacing: 0) {
            HStack {
                GlassBackButton { selectedID = nil }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(heading(item))
                        .font(.system(size: 22, weight: .semibold))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if !item.title.isEmpty, !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(.top, 4)
                    }
                    HStack(spacing: 8) {
                        Text(item.receivedAt.formatted(date: .abbreviated, time: .shortened))
                        if let group = item.group {
                            Text(group)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                    if !item.body.isEmpty {
                        Text(item.body)
                            .font(.system(size: 15))
                            .lineSpacing(6)
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 22)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()
            HStack(spacing: 8) {
                RedTitleButton(title: EverydayCopy.deleteNotice, bordered: true) {
                    confirmDeleteOne(item)
                }
                Spacer(minLength: 8)
                Button(EverydayCopy.copyText) { copyNotice(item) }
                if NoticeLink.openableURL(from: item.url) != nil {
                    Button(EverydayCopy.openLink) { openNoticeLink(item) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func collapsedPreview(_ item: ReceivedNotice) -> String {
        let body = previewText(item)
        if let group = item.group, !group.isEmpty {
            return body.isEmpty ? group : "\(body) · \(group)"
        }
        return body
    }

    private func confirmClearHistory() {
        confirm(
            message: EverydayCopy.clearHistoryConfirm,
            actionTitle: EverydayCopy.clearHistory
        ) {
            self.history.clear()
            self.selectedID = nil
            self.markedIDs.removeAll()
            self.rangeAnchor = nil
        }
    }

    /// 取消 is the default button. The destructive button is red. Cancel runs nothing.
    private func confirm(message: String, actionTitle: String, perform: @escaping () -> Void) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: EverydayCopy.cancel)
        alert.addButton(withTitle: actionTitle)
        if alert.buttons.count > 1 {
            let action = alert.buttons[1]
            action.hasDestructiveAction = true
            action.contentTintColor = .systemRed
        }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: window) { response in
                guard response == .alertSecondButtonReturn else { return }
                perform()
            }
        } else if alert.runModal() == .alertSecondButtonReturn {
            perform()
        }
    }

    private func confirmDeleteOne(_ item: ReceivedNotice) {
        confirm(message: EverydayCopy.deleteOneConfirm, actionTitle: EverydayCopy.deleteNotice) {
            self.deleteNotice(item)
            if self.selectedID == item.id {
                self.selectedID = nil
            }
        }
    }

    private func confirmDeleteMarked() {
        let ids = Set(markedNotices.map(\.id))
        guard !ids.isEmpty else { return }
        confirm(message: EverydayCopy.deleteManyConfirm(ids.count), actionTitle: EverydayCopy.deleteNotice) {
            self.history.delete(ids: ids)
            self.markedIDs.subtract(ids)
            if let anchor = self.rangeAnchor, !self.markedIDs.contains(anchor) {
                self.rangeAnchor = self.markedIDs.first
            }
        }
    }

    private func heading(_ item: ReceivedNotice) -> String {
        if !item.title.isEmpty { return item.title }
        if !item.subtitle.isEmpty { return item.subtitle }
        return EverydayCopy.receivedNotice
    }

    private func previewText(_ item: ReceivedNotice) -> String {
        if !item.body.isEmpty { return item.body }
        if !item.title.isEmpty { return item.subtitle }
        return ""
    }

    private func rowTime(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened)
        }
        if calendar.component(.year, from: date) == calendar.component(.year, from: Date()) {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    private func openNoticeLink(_ item: ReceivedNotice) {
        guard let url = NoticeLink.openableURL(from: item.url) else { return }
        NSWorkspace.shared.open(url)
    }

    private func copyNotice(_ item: ReceivedNotice) {
        guard writePasteboard(noticeText(item)) else { return }
        showCopied()
    }

    private func copyMarked() {
        let text = markedNotices.map(noticeText).filter { !$0.isEmpty }.joined(separator: "\n\n")
        guard writePasteboard(text) else { return }
        clearMarks()
        showCopied()
    }

    private func showCopied() {
        copyNoteToken += 1
        let token = copyNoteToken
        withAnimation(.easeOut(duration: 0.15)) {
            copyNote = EverydayCopy.copied
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            guard token == copyNoteToken else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                copyNote = nil
            }
        }
    }

    private func noticeText(_ item: ReceivedNotice) -> String {
        [item.title, item.subtitle, item.body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    /// Returns whether the general pasteboard now holds `text`. An empty string is a failure.
    private func writePasteboard(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if !pasteboard.setString(text, forType: .string) {
            let item = NSPasteboardItem()
            item.setString(text, forType: .string)
            guard pasteboard.writeObjects([item]) else { return false }
        }
        return pasteboard.string(forType: .string) == text
    }

    private func deleteNotice(_ item: ReceivedNotice) {
        history.delete(id: item.id)
        markedIDs.remove(item.id)
        if rangeAnchor == item.id {
            rangeAnchor = markedIDs.first
        }
    }

    private func clearMarks() {
        markedIDs.removeAll()
        rangeAnchor = nil
    }

    private func openOrMark(_ item: ReceivedNotice, flags rawFlags: NSEvent.ModifierFlags) {
        let flags = rawFlags.union(NSEvent.modifierFlags).intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command), flags.contains(.shift) {
            markedIDs.formUnion(rangeIDs(through: item.id))
            if rangeAnchor == nil { rangeAnchor = item.id }
            return
        }
        if flags.contains(.command) {
            if markedIDs.contains(item.id) {
                markedIDs.remove(item.id)
            } else {
                markedIDs.insert(item.id)
            }
            rangeAnchor = item.id
            return
        }
        if flags.contains(.shift) {
            markedIDs = rangeIDs(through: item.id)
            if rangeAnchor == nil { rangeAnchor = item.id }
            return
        }
        // A plain click while rows are marked leaves the mode. It does not open the message.
        if !markedIDs.isEmpty {
            clearMarks()
            return
        }
        selectedID = item.id
    }

    private func rangeIDs(through id: String) -> Set<String> {
        let ids = history.items.map(\.id)
        guard let end = ids.firstIndex(of: id) else { return [id] }
        let anchor = rangeAnchor.flatMap { ids.firstIndex(of: $0) } ?? end
        let lower = min(anchor, end)
        let upper = max(anchor, end)
        return Set(ids[lower...upper])
    }

    private func menuItems(for item: ReceivedNotice) -> [RowMenuItem] {
        var items = [
            RowMenuItem(title: EverydayCopy.copyText) { copyNotice(item) }
        ]
        if NoticeLink.openableURL(from: item.url) != nil {
            items.append(RowMenuItem(title: EverydayCopy.openLink) { openNoticeLink(item) })
        }
        items.append(RowMenuItem(title: EverydayCopy.deleteNotice, destructive: true) {
            let target = item
            DispatchQueue.main.async { self.confirmDeleteOne(target) }
        })
        items.append(RowMenuItem(title: EverydayCopy.clearHistory, destructive: true, separatorBefore: true) {
            DispatchQueue.main.async { confirmClearHistory() }
        })
        return items
    }

}

struct SettingsTabBar: View {
    @ObservedObject var tabs: PreferenceTabs

    private let items: [(PreferenceTabs.Tab, String)] = [
        (.notifications, EverydayCopy.notificationField),
        (.server, EverydayCopy.serverField),
        (.settings, EverydayCopy.settingsTab)
    ]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0.rawValue) { tab, title in
                Button {
                    tabs.tab = tab
                } label: {
                    Text(title)
                        .font(.system(size: NSFont.systemFontSize, weight: tabs.tab == tab ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(SegmentHitStyle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if tabs.tab == tab {
                        Capsule()
                            .fill(Color.primary.opacity(0.12))
                            .padding(1)
                    }
                }
            }
        }
        .padding(.horizontal, 2)
        .padding(.vertical, 1)
        .frame(width: 268, height: 30)
        .settingsGlassCapsule()
        .fixedSize(horizontal: true, vertical: true)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

private struct GlassBackButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.backward")
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: 32, height: 32)
        .fixedSize()
        .modifier(CircleGlass())
        .fixedSize()
        .accessibilityLabel(EverydayCopy.allMessages)
        .keyboardShortcut(.cancelAction)
    }
}

private struct CircleGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: Circle())
        } else {
            content
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.primary.opacity(0.12), lineWidth: 1))
        }
    }
}

/// Clicks in the list that miss every row. Row clicks are left to `RowClicker`.
private struct EmptyListClick: NSViewRepresentable {
    var onEmpty: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onEmpty: onEmpty)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.attach(view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onEmpty = onEmpty
        context.coordinator.attach(nsView)
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.remove()
    }

    final class Coordinator {
        var onEmpty: () -> Void
        private weak var host: NSView?
        private var monitor: Any?

        init(onEmpty: @escaping () -> Void) {
            self.onEmpty = onEmpty
        }

        func attach(_ view: NSView) {
            host = view
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
                self?.handle(event)
                return event
            }
        }

        func remove() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
            monitor = nil
        }

        private func handle(_ event: NSEvent) {
            guard let host, let window = host.window, event.window === window else { return }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            guard !flags.contains(.command), !flags.contains(.shift) else { return }
            guard clickMissesRows(event) else { return }
            DispatchQueue.main.async { [weak self] in
                self?.onEmpty()
            }
        }

        private func clickMissesRows(_ event: NSEvent) -> Bool {
            guard let content = event.window?.contentView else { return false }
            let point = content.convert(event.locationInWindow, from: nil)
            guard let hit = content.hitTest(point) else { return false }
            if hit is NSScroller { return false }
            var view: NSView? = hit
            var table: NSTableView?
            while let current = view {
                if current is NSScroller { return false }
                if let found = current as? NSTableView {
                    table = found
                    break
                }
                view = current.superview
            }
            guard let table else { return false }
            let local = table.convert(event.locationInWindow, from: nil)
            guard table.bounds.contains(local) else { return false }
            return table.row(at: local) < 0
        }
    }
}

/// Inset lists keep a tall scroll margin. Drop the top one so the first row sits under the traffic lights.
private struct ListTopMargin: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content.contentMargins(.top, 0, for: .scrollContent)
        } else {
            content
        }
    }
}

private struct SegmentHitStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

private extension View {
    @ViewBuilder
    func settingsGlassCapsule() -> some View {
        if #available(macOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self.background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
    }

}

/// Batch-bar control. An AppKit button stays clickable when a glass background is behind it.
private struct BarTextButton: NSViewRepresentable {
    var title: String
    var red = false
    var action: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: title, target: context.coordinator, action: #selector(Coordinator.press))
        button.setButtonType(.momentaryPushIn)
        button.bezelStyle = .inline
        button.isBordered = false
        button.font = .systemFont(ofSize: NSFont.systemFontSize)
        button.attributedTitle = Self.title(title, red: red)
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentHuggingPriority(.required, for: .vertical)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        button.attributedTitle = Self.title(title, red: red)
    }

    private static func title(_ title: String, red: Bool) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize)
        ]
        if red {
            attributes[.foregroundColor] = NSColor.systemRed
        }
        return NSAttributedString(string: title, attributes: attributes)
    }

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func press() { action() }
    }
}

private struct CapsuleFill: View {
    var body: some View {
        if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.regular, in: Capsule())
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
    }
}

private struct CopyToast: View {
    var body: some View {
        Text(EverydayCopy.copied)
            .font(.callout)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .fixedSize()
            .background {
                CapsuleFill()
                    .allowsHitTesting(false)
            }
    }
}

/// Bordered or plain button whose title stays red. A SwiftUI destructive role does not color the label on macOS.
struct RedTitleButton: NSViewRepresentable {
    var title: String
    var bordered = true
    var action: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: title, target: context.coordinator, action: #selector(Coordinator.press))
        button.setButtonType(.momentaryPushIn)
        button.bezelStyle = bordered ? .rounded : .inline
        button.isBordered = bordered
        button.contentTintColor = .systemRed
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.attributedTitle = Self.redTitle(title)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        button.attributedTitle = Self.redTitle(title)
        button.isBordered = bordered
    }

    private static func redTitle(_ title: String) -> NSAttributedString {
        NSAttributedString(
            string: title,
            attributes: [
                .foregroundColor: NSColor.systemRed,
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize)
            ]
        )
    }

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func press() { action() }
    }
}

struct RowMenuItem {
    var title: String
    var destructive = false
    var separatorBefore = false
    var action: () -> Void
}

/// Left click reports modifier flags. Right click builds a system menu, so Command-click is not swallowed by a SwiftUI button.
private struct RowClicker: NSViewRepresentable {
    var onLeft: (NSEvent.ModifierFlags) -> Void
    var menuItems: () -> [RowMenuItem]

    func makeCoordinator() -> Coordinator {
        Coordinator(onLeft: onLeft, menuItems: menuItems)
    }

    func makeNSView(context: Context) -> ClickView {
        let view = ClickView()
        view.coordinator = context.coordinator
        return view
    }

    func updateNSView(_ nsView: ClickView, context: Context) {
        context.coordinator.onLeft = onLeft
        context.coordinator.menuItems = menuItems
        nsView.coordinator = context.coordinator
    }

    final class Coordinator: NSObject {
        var onLeft: (NSEvent.ModifierFlags) -> Void
        var menuItems: () -> [RowMenuItem]

        init(onLeft: @escaping (NSEvent.ModifierFlags) -> Void, menuItems: @escaping () -> [RowMenuItem]) {
            self.onLeft = onLeft
            self.menuItems = menuItems
        }

        @objc func fire(_ sender: NSMenuItem) {
            (sender.representedObject as? Handler)?.run()
        }

        func makeMenu() -> NSMenu {
            let menu = NSMenu()
            for entry in menuItems() {
                if entry.separatorBefore {
                    menu.addItem(.separator())
                }
                let item = NSMenuItem(title: entry.title, action: #selector(fire(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = Handler(entry.action)
                if entry.destructive {
                    item.attributedTitle = NSAttributedString(
                        string: entry.title,
                        attributes: [.foregroundColor: NSColor.systemRed]
                    )
                }
                menu.addItem(item)
            }
            return menu
        }
    }

    final class Handler: NSObject {
        let run: () -> Void
        init(_ run: @escaping () -> Void) { self.run = run }
    }

    final class ClickView: NSView {
        weak var coordinator: Coordinator?

        override func mouseDown(with event: NSEvent) {
            coordinator?.onLeft(event.modifierFlags)
        }

        override func rightMouseDown(with event: NSEvent) {
            setMenuHighlight(true)
            super.rightMouseDown(with: event)
            setMenuHighlight(false)
        }

        override func menu(for event: NSEvent) -> NSMenu? {
            coordinator?.makeMenu()
        }

        /// Drawn immediately, because a context menu tracks inside `rightMouseDown` and blocks SwiftUI updates.
        private func setMenuHighlight(_ on: Bool) {
            let color = on ? NSColor.controlAccentColor.withAlphaComponent(0.24) : nil
            if let row = enclosingTableRow() {
                row.backgroundColor = color ?? .clear
                row.needsDisplay = true
                row.displayIfNeeded()
            }
            wantsLayer = true
            layer?.backgroundColor = color?.cgColor
            needsDisplay = true
            displayIfNeeded()
        }

        private func enclosingTableRow() -> NSTableRowView? {
            var view: NSView? = self
            while let current = view {
                if let row = current as? NSTableRowView {
                    return row
                }
                view = current.superview
            }
            return nil
        }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override var mouseDownCanMoveWindow: Bool { false }
    }
}

private extension View {
    @ViewBuilder
    func macGroupedForm() -> some View {
        if #available(macOS 13.0, *) {
            self.formStyle(.grouped)
        } else {
            self
        }
    }

    @ViewBuilder
    func macSwitchToggle() -> some View {
        if #available(macOS 13.0, *) {
            self.toggleStyle(.switch)
        } else {
            self
        }
    }
}
