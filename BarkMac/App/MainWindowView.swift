import AppKit
import SwiftUI

struct MainWindowView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var history: ReceivedHistoryModel
    @ObservedObject var tabs: PreferenceTabs
    let requestPermission: () -> Void
    @State private var copied = false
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
        .background(Color(nsColor: .windowBackgroundColor))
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
        Form {
            Section {
                TextField("", text: $model.addressDraft, prompt: Text(EverydayCopy.addressPlaceholder))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { model.saveDraft() }
                HStack(spacing: 8) {
                    Button(EverydayCopy.save) { model.saveDraft() }
                        .keyboardShortcut(.defaultAction)
                    if !model.addressDraft.isEmpty || !model.serverAddress.isEmpty {
                        Button(EverydayCopy.clear, action: clearAddress)
                    }
                }
                if let addressError = model.addressError {
                    Text(addressError)
                        .font(.callout)
                        .foregroundStyle(Color(nsColor: .systemRed))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let notice = serverNotice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text(EverydayCopy.serverField)
            }
            Section {
                linkLine
            } header: {
                Text(EverydayCopy.linkField)
            }
            Section {
                if model.savedServers.isEmpty {
                    Text(EverydayCopy.noSavedServers)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.savedServers, id: \.self) { address in
                        Button {
                            model.selectServer(address)
                        } label: {
                            HStack(spacing: 8) {
                                Text(address)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if address == model.serverAddress {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(EverydayCopy.removeServer) { model.removeServer(address) }
                        }
                    }
                }
            } header: {
                Text(EverydayCopy.savedServers)
            }
        }
        .macGroupedForm()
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

    private var serverNotice: String? {
        EverydayCopy.serverNotice(for: model.addressDraft) ?? EverydayCopy.serverNotice(for: model.serverAddress)
    }

    private var pushURL: String? {
        PushLink.copyableURL(baseAddress: model.serverAddress, independentKey: model.independentKey)
    }

    private func clearAddress() {
        model.addressDraft = ""
        model.saveDraft()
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

    private var selected: ReceivedNotice? {
        guard let selectedID else { return nil }
        return history.items.first { $0.id == selectedID }
    }

    var body: some View {
        Group {
            if let item = selected {
                messageDetail(item)
            } else if history.items.isEmpty {
                Text(EverydayCopy.noMessages)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(history.items) { item in
                        Button {
                            selectedID = item.id
                        } label: {
                            messageRow(item)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(EverydayCopy.clearHistory, role: .destructive) {
                                DispatchQueue.main.async { confirmClearHistory() }
                            }
                        }
                    }
                }
                .listStyle(.inset)
            }
        }
        .onAppear { history.importDelivered() }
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
            HStack(spacing: 8) {
                Button {
                    selectedID = nil
                } label: {
                    Label(EverydayCopy.allMessages, systemImage: "chevron.backward")
                }
                .buttonStyle(.borderless)
                .keyboardShortcut(.cancelAction)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(heading(item))
                        .font(.system(size: 22, weight: .semibold))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if !item.title.isEmpty, !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                    HStack(spacing: 8) {
                        Text(item.receivedAt.formatted(date: .abbreviated, time: .shortened))
                            .foregroundStyle(.secondary)
                        if let group = item.group {
                            Text(group)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.primary.opacity(0.06), in: Capsule())
                        }
                    }
                    .font(.callout)
                    if !item.body.isEmpty {
                        Text(item.body)
                            .font(.body)
                            .lineSpacing(4)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(
                                Color(nsColor: .textBackgroundColor),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                            )
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()
            HStack(spacing: 8) {
                Button(EverydayCopy.copyText) { copyNotice(item) }
                if NoticeLink.openableURL(from: item.url) != nil {
                    Button(EverydayCopy.openLink) { openNoticeLink(item) }
                }
                Spacer(minLength: 8)
                Button(EverydayCopy.deleteNotice, role: .destructive) {
                    history.delete(id: item.id)
                    selectedID = nil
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
        let alert = NSAlert()
        alert.messageText = EverydayCopy.clearHistoryConfirm
        alert.alertStyle = .warning
        alert.addButton(withTitle: EverydayCopy.cancel)
        alert.addButton(withTitle: EverydayCopy.clearHistory)
        let clear = { self.history.clear(); self.selectedID = nil }
        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            alert.beginSheetModal(for: window) { response in
                guard response == .alertSecondButtonReturn else { return }
                clear()
            }
        } else if alert.runModal() == .alertSecondButtonReturn {
            clear()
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
        let text = [item.title, item.subtitle, item.body]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        guard !text.isEmpty else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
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
                            .padding(2)
                    }
                }
            }
        }
        .padding(3)
        .frame(width: 276, height: 36)
        .settingsGlassCapsule()
        .fixedSize(horizontal: true, vertical: true)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .center)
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
