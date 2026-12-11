import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Folded sections for encryption, sounds, backup, and version.
struct SettingsExtras: View {
    @ObservedObject var model: AppModel
    @ObservedObject var history: ReceivedHistoryModel
    @State private var backupNote = ""

    var body: some View {
        DisclosureGroup(EverydayCopy.encryptionSection) {
            VStack(alignment: .leading, spacing: 8) {
                picker(EverydayCopy.algorithmField, selection: $model.crypto.algorithm, options: CryptoSettings.algorithms)
                picker(EverydayCopy.modeField, selection: $model.crypto.mode, options: CryptoSettings.modes)
                Picker(EverydayCopy.paddingField, selection: $model.crypto.padding) {
                    Text("PKCS7").tag("pkcs7")
                    Text(EverydayCopy.paddingNone).tag("noPadding")
                }
                SecureField(EverydayCopy.cryptoKeyField, text: $model.crypto.key)
                TextField(EverydayCopy.ivField, text: $model.crypto.iv)
                Button(EverydayCopy.save) { model.saveCrypto() }
                if let note = model.cryptoNote, !note.isEmpty {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(Color(nsColor: .systemRed))
                }
            }
            .padding(.top, 4)
        }
        DisclosureGroup(EverydayCopy.soundsSection) {
            VStack(alignment: .leading, spacing: 8) {
                if model.soundNames.isEmpty {
                    Text(EverydayCopy.noSounds)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.soundNames, id: \.self) { name in
                        Text(name)
                            .contextMenu {
                                Button(EverydayCopy.deleteNotice) { model.removeSound(name) }
                            }
                    }
                }
                Button(EverydayCopy.addSound, action: addSound)
            }
            .padding(.top, 4)
        }
        DisclosureGroup(EverydayCopy.backupSection) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Button(EverydayCopy.exportMessages, action: exportMessages)
                    Button(EverydayCopy.importMessages, action: importMessages)
                }
                if !backupNote.isEmpty {
                    Text(backupNote)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 4)
        }
        DisclosureGroup(EverydayCopy.aboutSection) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(EverydayCopy.versionField)
                    Spacer()
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Text(EverydayCopy.deviceTokenField)
                    Spacer()
                    Text(model.deviceTokenPreview.isEmpty ? EverydayCopy.noDeviceToken : model.deviceTokenPreview)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if model.copyableDeviceToken() != nil {
                        Button(EverydayCopy.copyText, action: copyToken)
                    }
                }
            }
            .padding(.top, 4)
        }
    }

    private func picker(_ title: String, selection: Binding<String>, options: [String]) -> some View {
        Picker(title, selection: selection) {
            ForEach(options, id: \.self) { Text($0).tag($0) }
        }
    }

    private func addSound() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = SoundLibrary.allowedExtensions.compactMap { UTType(filenameExtension: $0) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        model.installSound(from: url)
    }

    private func exportMessages() {
        guard let data = history.exportData() else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "bark-messages.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data.write(to: url, options: .atomic)
            backupNote = EverydayCopy.exported
        } catch {
            backupNote = EverydayCopy.exportFailed
        }
    }

    private func importMessages() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            backupNote = EverydayCopy.importFailed
            return
        }
        if history.importData(data) == nil {
            backupNote = EverydayCopy.importFailed
        } else {
            backupNote = EverydayCopy.imported
        }
    }

    private func copyToken() {
        guard let token = model.copyableDeviceToken() else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(token, forType: .string)
    }
}
