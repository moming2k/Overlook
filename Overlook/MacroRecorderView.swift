import SwiftUI

// MARK: - MacroRecorderView

/// Popover panel for managing and replaying recorded macro sequences.
struct MacroRecorderView: View {
    @EnvironmentObject var macroRecorderManager: MacroRecorderManager
    @EnvironmentObject var kvmDeviceManager: KVMDeviceManager

    @State private var newRecordingName: String = ""
    @State private var isNamingRecording: Bool = false
    @State private var editingRecording: MacroRecording?
    @State private var editingName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Title row
            HStack {
                Text("Macro Recorder")
                    .font(.headline)
                Spacer()
                if macroRecorderManager.isReplaying {
                    Label("Replaying…", systemImage: "play.circle.fill")
                        .font(.caption)
                        .foregroundColor(.green)
                }
            }

            // Recording state
            if macroRecorderManager.isRecording {
                recordingIndicator
            } else {
                Button(action: { macroRecorderManager.startRecording() }) {
                    Label("Start Recording", systemImage: "record.circle")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(macroRecorderManager.isReplaying || kvmDeviceManager.glkvmClient == nil)
                .help(kvmDeviceManager.glkvmClient == nil ? "Connect to a KVM device first" : "Begin recording input")
            }

            Divider()

            // Saved macros list
            if macroRecorderManager.recordings.isEmpty {
                Text("No macros saved yet.\nRecord a sequence to get started.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(macroRecorderManager.recordings) { recording in
                            macroRow(recording)
                        }
                    }
                }
                .frame(maxHeight: 220)
            }
        }
        .padding(14)
        .frame(width: 300)
    }

    // MARK: - Recording indicator

    private var recordingIndicator: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(.red)
                    .frame(width: 10, height: 10)
                    .opacity(0.9)
                Text("Recording… \(macroRecorderManager.currentRecordingSteps.count) steps")
                    .font(.caption)
                    .foregroundColor(.red)
                Spacer()
                Button("Cancel") {
                    macroRecorderManager.cancelRecording()
                    isNamingRecording = false
                    newRecordingName = ""
                }
                .font(.caption)
                .controlSize(.small)

                Button("Stop & Save") {
                    isNamingRecording = true
                }
                .font(.caption)
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(8)
            .background(Color.red.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 6))

            if isNamingRecording {
                HStack(spacing: 6) {
                    TextField("Macro name…", text: $newRecordingName)
                        .textFieldStyle(.roundedBorder)
                        .font(.caption)
                    Button("Save") {
                        macroRecorderManager.stopRecording(name: newRecordingName)
                        newRecordingName = ""
                        isNamingRecording = false
                    }
                    .font(.caption)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .disabled(newRecordingName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    // MARK: - Macro row

    private func macroRow(_ recording: MacroRecording) -> some View {
        HStack(spacing: 6) {
            if editingRecording?.id == recording.id {
                TextField("Name", text: $editingName)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption)
                Button("OK") {
                    macroRecorderManager.renameRecording(recording, name: editingName)
                    editingRecording = nil
                    editingName = ""
                }
                .font(.caption)
                .controlSize(.small)
                .disabled(editingName.trimmingCharacters(in: .whitespaces).isEmpty)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(recording.name)
                        .font(.caption)
                        .fontWeight(.medium)
                        .lineLimit(1)
                    Text("\(recording.steps.count) steps")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()

                // Rename
                Button(action: {
                    editingName = recording.name
                    editingRecording = recording
                }) {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.plain)
                .font(.caption)
                .help("Rename")

                // Replay
                Button(action: { macroRecorderManager.replayRecording(recording) }) {
                    Image(systemName: "play.fill")
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.green)
                .disabled(
                    macroRecorderManager.isReplaying ||
                    macroRecorderManager.isRecording ||
                    kvmDeviceManager.glkvmClient == nil
                )
                .help("Replay macro")

                // Delete
                Button(action: { macroRecorderManager.deleteRecording(recording) }) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundColor(.red)
                .help("Delete macro")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
