#if os(iOS)
import Foundation
import JarvisCore

/// Creates the app-owned notes database in Application Support, not in a shared container.
enum LocalNotesRepositoryFactory {
    static func make() throws -> SQLiteNotesRepository {
        let applicationSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let jarvisDirectory = applicationSupport.appendingPathComponent("Jarvis", isDirectory: true)
        let databaseURL = jarvisDirectory.appendingPathComponent("notes.sqlite", isDirectory: false)
        return try SQLiteNotesRepository(databaseURL: databaseURL)
    }
}
#endif
