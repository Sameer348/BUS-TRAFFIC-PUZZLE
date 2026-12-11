import Foundation
import Observation

/// Loads and saves `PlayerProgress` as a JSON file in the app's own Application Support folder.
/// Nothing leaves the device: no iCloud, no network, no analytics.
@MainActor
@Observable
final class ProgressStore {
    static let shared = ProgressStore()

    var progress: PlayerProgress {
        didSet { if progress != oldValue { save() } }
    }

    let fileURL: URL

    init(fileURL: URL? = nil) {
        let url = fileURL ?? ProgressStore.defaultURL()
        self.fileURL = url
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(PlayerProgress.self, from: data) {
            progress = decoded
        } else {
            progress = PlayerProgress()
        }
    }

    static func defaultURL() -> URL {
        let fm = FileManager.default
        let base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("BusRush", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("progress.json")
    }

    func save() {
        do {
            let data = try JSONEncoder().encode(progress)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // A failed save is retried on the next change; there is nowhere else to report it.
        }
    }

    func resetAll() {
        let keepSettings = progress.settings
        progress = PlayerProgress()
        progress.settings = keepSettings
    }

    var settings: GameSettings {
        get { progress.settings }
        set { progress.settings = newValue }
    }
}
