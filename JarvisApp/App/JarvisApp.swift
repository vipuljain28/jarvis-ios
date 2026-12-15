#if os(iOS) && canImport(SwiftUI)
import SwiftUI

@main
struct JarvisApp: App {
    @StateObject private var services = JarvisAppServices()

    var body: some Scene {
        WindowGroup {
            JarvisRootView(services: services)
        }
    }
}
#endif
