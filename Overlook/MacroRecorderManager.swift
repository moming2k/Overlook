import Foundation
import Combine

// MARK: - MacroStep

struct MacroStep: Codable, Identifiable {
    var id: UUID = UUID()

    enum StepType: String, Codable {
        case mouseMove
        case mouseClick
        case keyPress
        case typeText
        case delay
    }

    var type: StepType
    var hidX: Int?
    var hidY: Int?
    var button: String?
    var key: String?
    var text: String?
    var delayMs: Int?
}

// MARK: - MacroRecording

struct MacroRecording: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var steps: [MacroStep]
    var createdAt: Date = Date()
}

// MARK: - MacroRecorderManager

@MainActor
final class MacroRecorderManager: ObservableObject {
    static let defaultsKey = "overlook.macroRecordings.v1"

    @Published var recordings: [MacroRecording] = []
    @Published var isRecording: Bool = false
    @Published var isReplaying: Bool = false
    @Published var currentRecordingSteps: [MacroStep] = []

    private weak var inputManager: InputManager?
    private weak var kvmDeviceManager: KVMDeviceManager?

    init() {
        load()
    }

    func setup(inputManager: InputManager, kvmDeviceManager: KVMDeviceManager) {
        self.inputManager = inputManager
        self.kvmDeviceManager = kvmDeviceManager
    }

    // MARK: - Recording

    func startRecording() {
        currentRecordingSteps = []
        isRecording = true
    }

    func stopRecording(name: String) {
        isRecording = false
        guard !currentRecordingSteps.isEmpty else { return }
        let finalName = name.trimmingCharacters(in: .whitespaces).isEmpty
            ? "Macro \(recordings.count + 1)"
            : name.trimmingCharacters(in: .whitespaces)
        let recording = MacroRecording(name: finalName, steps: currentRecordingSteps)
        recordings.append(recording)
        currentRecordingSteps = []
        save()
    }

    func cancelRecording() {
        isRecording = false
        currentRecordingSteps = []
    }

    // MARK: - Step capture helpers (called from UI or input hooks)

    func recordMouseMove(hidX: Int, hidY: Int) {
        guard isRecording else { return }
        // Throttle: only record if position changed significantly from last move step
        if let last = currentRecordingSteps.last, last.type == .mouseMove,
           let lx = last.hidX, let ly = last.hidY,
           abs(lx - hidX) < 200 && abs(ly - hidY) < 200 {
            return
        }
        currentRecordingSteps.append(MacroStep(type: .mouseMove, hidX: hidX, hidY: hidY))
    }

    func recordMouseClick(hidX: Int, hidY: Int, button: String) {
        guard isRecording else { return }
        // Ensure mouse is at position before click
        if let last = currentRecordingSteps.last,
           !(last.type == .mouseMove && last.hidX == hidX && last.hidY == hidY) {
            currentRecordingSteps.append(MacroStep(type: .mouseMove, hidX: hidX, hidY: hidY))
        }
        currentRecordingSteps.append(MacroStep(type: .mouseClick, hidX: hidX, hidY: hidY, button: button))
    }

    func recordKeyPress(key: String) {
        guard isRecording else { return }
        currentRecordingSteps.append(MacroStep(type: .keyPress, key: key))
    }

    func recordTypeText(text: String) {
        guard isRecording else { return }
        // Merge with previous typeText step if adjacent for compactness
        if !currentRecordingSteps.isEmpty,
           currentRecordingSteps[currentRecordingSteps.count - 1].type == .typeText {
            currentRecordingSteps[currentRecordingSteps.count - 1].text =
                (currentRecordingSteps[currentRecordingSteps.count - 1].text ?? "") + text
        } else {
            currentRecordingSteps.append(MacroStep(type: .typeText, text: text))
        }
    }

    func addDelayStep(ms: Int) {
        guard isRecording else { return }
        currentRecordingSteps.append(MacroStep(type: .delay, delayMs: ms))
    }

    // MARK: - Replay

    func replayRecording(_ recording: MacroRecording) {
        guard !isReplaying else { return }
        guard let ws = inputManager?.agentWebSocketClient else { return }
        isReplaying = true
        Task { @MainActor in
            defer { isReplaying = false }
            for step in recording.steps {
                switch step.type {
                case .mouseMove:
                    if let x = step.hidX, let y = step.hidY {
                        try? await ws.sendHidMouseMove(toX: x, toY: y)
                        inputManager?.lastMouseX = x
                        inputManager?.lastMouseY = y
                    }
                case .mouseClick:
                    if let x = step.hidX, let y = step.hidY {
                        try? await ws.sendHidMouseMove(toX: x, toY: y)
                        inputManager?.lastMouseX = x
                        inputManager?.lastMouseY = y
                        try? await Task.sleep(nanoseconds: 80_000_000)
                    }
                    let btn = step.button ?? "left"
                    try? await ws.sendHidMouseButton(button: btn, state: true)
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    try? await ws.sendHidMouseButton(button: btn, state: false)
                    try? await Task.sleep(nanoseconds: 100_000_000)

                case .keyPress:
                    if let key = step.key, let client = kvmDeviceManager?.glkvmClient {
                        let keys = key.components(separatedBy: "+")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                        if keys.count > 1 {
                            try? await client.sendHidShortcut(keys: keys)
                        } else {
                            try? await client.sendHidKey(key: key)
                        }
                    }

                case .typeText:
                    if let text = step.text, let client = kvmDeviceManager?.glkvmClient {
                        try? await client.hidPrint(text: text)
                    }

                case .delay:
                    let ms = step.delayMs ?? 500
                    try? await Task.sleep(nanoseconds: UInt64(ms) * 1_000_000)
                }
                // Small gap between steps
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
    }

    // MARK: - CRUD

    func deleteRecording(_ recording: MacroRecording) {
        recordings.removeAll { $0.id == recording.id }
        save()
    }

    func renameRecording(_ recording: MacroRecording, name: String) {
        guard let idx = recordings.firstIndex(where: { $0.id == recording.id }) else { return }
        recordings[idx].name = name
        save()
    }

    func moveRecordings(from source: IndexSet, to destination: Int) {
        recordings.move(fromOffsets: source, toOffset: destination)
        save()
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(recordings) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
              let decoded = try? JSONDecoder().decode([MacroRecording].self, from: data)
        else { return }
        recordings = decoded
    }
}
