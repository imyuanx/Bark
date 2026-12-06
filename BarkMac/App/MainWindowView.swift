import AppKit
import SwiftUI

struct MainWindowView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var tabs: PreferenceTabs
    let requestPermission: () -> Void
    @State private var copied = false

    var body: some View {
        Group {
            switch tabs.tab {
            case .notifications:
                notificationsForm
            case .server:
                serverForm
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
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
            Section {
                historyLine
                    .frame(maxWidth: .infinity, alignment: .leading)
            } header: {
                Text(EverydayCopy.historyField)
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
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(EverydayCopy.serverField)
                    .font(.headline)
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
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(EverydayCopy.linkField)
                    .font(.headline)
                linkLine
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var historyLine: some View {
        if let latest = LocalHistory.latest() {
            Text(latest.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "一条通知" : latest.title)
                .lineLimit(2)
        } else {
            Text(EverydayCopy.noMessages)
                .foregroundStyle(.secondary)
        }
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

private extension View {
    @ViewBuilder
    func macGroupedForm() -> some View {
        if #available(macOS 13.0, *) {
            self.formStyle(.grouped)
        } else {
            self
        }
    }
}
