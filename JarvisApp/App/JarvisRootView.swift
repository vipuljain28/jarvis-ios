#if os(iOS) && canImport(SwiftUI)
import SwiftUI

struct JarvisRootView: View {
    @ObservedObject var services: JarvisAppServices

    var body: some View {
        TabView {
            AssistantView(services: services)
                .tabItem { Label("Assistant", systemImage: "waveform") }

            if let repository = services.notesRepository {
                NotesView(repository: repository)
                    .tabItem { Label("Notes", systemImage: "note.text") }
            } else {
                ContentUnavailableView(
                    "Notes Unavailable",
                    systemImage: "lock.fill",
                    description: Text(services.initializationError ?? "The protected notes store could not be opened.")
                )
                .tabItem { Label("Notes", systemImage: "note.text") }
            }

            SettingsAndModelsView(services: services)
                .tabItem { Label("Models & Tools", systemImage: "slider.horizontal.3") }
        }
    }
}
#endif
