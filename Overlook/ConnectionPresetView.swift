import SwiftUI

// MARK: - ConnectionPresetView

/// Popover panel for managing saved KVM connection presets.
struct ConnectionPresetView: View {
    @EnvironmentObject var presetManager: ConnectionPresetManager
    @EnvironmentObject var kvmDeviceManager: KVMDeviceManager

    var onConnect: (ConnectionPreset) -> Void

    @State private var isAddingPreset = false
    @State private var editingPreset: ConnectionPreset?

    @State private var draftName = ""
    @State private var draftHost = ""
    @State private var draftPort = "443"
    @State private var draftPassword = ""
    @State private var draftVideoQuality = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Text("Connection Presets")
                    .font(.headline)
                Spacer()
                Button(action: startAdd) {
                    Image(systemName: "plus")
                }
                .help("Add new preset")
                .disabled(isAddingPreset || editingPreset != nil)
            }

            // Inline form
            if isAddingPreset || editingPreset != nil {
                presetForm
            }

            Divider()

            // Preset list
            if presetManager.presets.isEmpty {
                Text("No presets saved.\nAdd a preset to connect with one click.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(presetManager.presets) { preset in
                            presetRow(preset)
                        }
                    }
                }
                .frame(maxHeight: 220)
            }
        }
        .padding(14)
        .frame(width: 320)
    }

    // MARK: - Preset form

    private var presetForm: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(editingPreset != nil ? "Edit Preset" : "New Preset")
                .font(.caption)
                .fontWeight(.semibold)

            TextField("Name (e.g. Office KVM)", text: $draftName)
                .textFieldStyle(.roundedBorder)
                .font(.caption)

            HStack(spacing: 6) {
                TextField("Host / IP", text: $draftHost)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                TextField("Port", text: $draftPort)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                    .frame(width: 60)
            }

            SecureField("Password (optional)", text: $draftPassword)
                .textFieldStyle(.roundedBorder)
                .font(.caption)

            HStack {
                Button("Cancel", action: cancelForm)
                    .font(.caption)
                    .controlSize(.small)
                Spacer()
                Button(editingPreset != nil ? "Update" : "Save", action: saveForm)
                    .font(.caption)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(
                        draftName.trimmingCharacters(in: .whitespaces).isEmpty ||
                        draftHost.trimmingCharacters(in: .whitespaces).isEmpty
                    )
            }
        }
        .padding(10)
        .background(Color(NSColor.windowBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 0.5)
        )
    }

    // MARK: - Preset row

    private func presetRow(_ preset: ConnectionPreset) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(preset.name)
                    .font(.caption)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text("\(preset.host):\(preset.port)")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()

            // Edit
            Button(action: {
                populateDraft(from: preset)
                editingPreset = preset
                isAddingPreset = false
            }) {
                Image(systemName: "pencil")
            }
            .buttonStyle(.plain)
            .font(.caption)
            .help("Edit preset")

            // Connect
            Button(action: { onConnect(preset) }) {
                Image(systemName: "personalhotspot")
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundColor(.blue)
            .help("Connect to \(preset.name)")

            // Delete
            Button(action: { presetManager.deletePreset(preset) }) {
                Image(systemName: "trash")
            }
            .buttonStyle(.plain)
            .font(.caption)
            .foregroundColor(.red)
            .help("Delete preset")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    // MARK: - Helpers

    private func startAdd() {
        editingPreset = nil
        draftName = ""; draftHost = ""; draftPort = "443"
        draftPassword = ""; draftVideoQuality = ""
        isAddingPreset = true
    }

    private func populateDraft(from preset: ConnectionPreset) {
        draftName = preset.name
        draftHost = preset.host
        draftPort = String(preset.port)
        draftPassword = preset.password
        draftVideoQuality = preset.videoQuality
    }

    private func cancelForm() {
        isAddingPreset = false
        editingPreset = nil
    }

    private func saveForm() {
        let port = Int(draftPort) ?? 443
        if let existing = editingPreset {
            var updated = existing
            updated.name = draftName.trimmingCharacters(in: .whitespaces)
            updated.host = draftHost.trimmingCharacters(in: .whitespaces)
            updated.port = port
            updated.password = draftPassword
            updated.videoQuality = draftVideoQuality
            presetManager.updatePreset(updated)
        } else {
            let preset = ConnectionPreset(
                name: draftName.trimmingCharacters(in: .whitespaces),
                host: draftHost.trimmingCharacters(in: .whitespaces),
                port: port,
                password: draftPassword,
                videoQuality: draftVideoQuality,
                edidProfile: ""
            )
            presetManager.addPreset(preset)
        }
        cancelForm()
    }
}
