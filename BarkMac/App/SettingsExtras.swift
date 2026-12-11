import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Encryption, sounds, backup, and version, laid out as grouped settings sections.
struct SettingsExtras: View {
    @ObservedObject var model: AppModel
    @ObservedObject var history: ReceivedHistoryModel
    @State private var backupNote = ""

    var body: some View {
        Section {
            Picker(EverydayCopy.algorithmField, selection: $model.crypto.algorithm) {
                ForEach(CryptoSettings.algorithms, id: \.self) { Text($0) }
            }
            Picker(EverydayCopy.modeField, selection: $model.crypto.mode) {
                ForEach(CryptoSettings.modes, id: \.self) { Text($0) }
            }
            Picker(EverydayCopy.paddingField, selection: $model.crypto.padding) {
                Text("PKCS7").tag("pkcs7")
                Text(EverydayCopy.paddingNone).tag("noPadding")
            }
            SecureField(EverydayCopy.cryptoKeyField, text: $model.crypto.key)
            TextField(EverydayCopy.ivField, text: $model.crypto.iv)
            HStack {
                Button(EverydayCopy.save) { model.saveCrypto() }
                if let note = model.cryptoNote, !note.isEmpty {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(Color(nsColor: .systemRed))
                }
            }
        } header: {
            Text(EverydayCopy.encryptionSection)
        }

        Section {
            ForEach(SoundLibrary.presetNames, id: \.self) { name in
                HStack {
                    Text(name)
                    Spacer()
                    Button(EverydayCopy.playSound) { SoundPlayback.playPreset(name) }
                }
            }
        } header: {
            Text(EverydayCopy.builtinSounds)
        }

        Section {
            if model.soundNames.isEmpty {
                Text(EverydayCopy.noSounds)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.soundNames, id: \.self) { name in
                    HStack {
                        Text(name)
                        Spacer()
                        Button(EverydayCopy.playSound) { playCustom(name) }
                    }
                    .contextMenu {
                        Button(EverydayCopy.deleteNotice) { model.removeSound(name) }
                    }
                }
            }
            Button(EverydayCopy.addSound, action: addSound)
        } header: {
            Text(EverydayCopy.mySounds)
        }

        Section {
            HStack(spacing: 8) {
                Button(EverydayCopy.exportMessages, action: exportMessages)
                Button(EverydayCopy.importMessages, action: importMessages)
            }
            if !backupNote.isEmpty {
                Text(backupNote)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(EverydayCopy.backupSection)
        }

        Section {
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
        } header: {
            Text(EverydayCopy.aboutSection)
        }
    }

    private func playCustom(_ name: String) {
        guard let url = SoundLibrary.existingFile(named: name, in: model.soundsDirectory()),
              let sound = NSSound(contentsOf: url, byReference: true) else {
            return
        }
        sound.play()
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
