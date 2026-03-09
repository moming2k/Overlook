import Foundation
import Combine

// MARK: - ConnectionPreset

struct ConnectionPreset: Identifiable, Codable {
    var id: UUID = UUID()
    var name: String
    var host: String
    var port: Int
    /// Stored plaintext in UserDefaults (matches project convention — Keychain is code-signing-bound).
    var password: String
    /// Optional video quality hint, e.g. "high", "medium", "low", or "" for device default.
    var videoQuality: String
    /// Optional EDID preset name, or "" for device default.
    var edidProfile: String
    var createdAt: Date = Date()
}

// MARK: - ConnectionPresetManager

@MainActor
final class ConnectionPresetManager: ObservableObject {
    static let defaultsKey = "overlook.connectionPresets.v1"

    @Published var presets: [ConnectionPreset] = []

    init() {
        load()
    }

    // MARK: - CRUD

    func addPreset(_ preset: ConnectionPreset) {
        presets.append(preset)
        save()
    }

    func updatePreset(_ preset: ConnectionPreset) {
        guard let idx = presets.firstIndex(where: { $0.id == preset.id }) else { return }
        presets[idx] = preset
        save()
    }

    func deletePreset(_ preset: ConnectionPreset) {
        presets.removeAll { $0.id == preset.id }
        save()
    }

    func movePresets(from source: IndexSet, to destination: Int) {
        presets.move(fromOffsets: source, toOffset: destination)
        save()
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(presets) else { return }
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: Self.defaultsKey),
              let decoded = try? JSONDecoder().decode([ConnectionPreset].self, from: data)
        else { return }
        presets = decoded
    }
}
