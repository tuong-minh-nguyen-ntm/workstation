import SwiftUI
import SwiftData

@main
struct WorkstationApp: App {
    @StateObject private var store = WorkstationStore()
    @AppStorage("ws_theme_mode") private var themeModeRaw: String = WSThemeMode.light.rawValue

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([WSProject.self, WSTask.self, WSActivity.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create Workstation ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(store)
                .preferredColorScheme(themeModeRaw == WSThemeMode.dark.rawValue ? .dark : .light)
        }
        .modelContainer(sharedModelContainer)
    }
}
