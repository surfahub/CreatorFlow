import SwiftUI
import SwiftData

@main
@MainActor
struct ContentPlannerApp: App {
    @State private var bootstrap: Result<ContentStore, Error>
    @State private var schedulePreferences = SchedulePreferences.forApp()

    init() {
        _bootstrap = State(initialValue: Self.makeStore())
    }

    var body: some Scene {
        WindowGroup {
            switch bootstrap {
            case .success(let store):
                ContentView(store: store)
                    .environment(schedulePreferences)
                    .preferredColorScheme(.dark)
            case .failure:
                ContentUnavailableView {
                    Label("Workspace unavailable", systemImage: "exclamationmark.triangle")
                } description: {
                    Text("CreatorFlow couldn't open its local workspace. Your existing plans have not been deleted by this error.")
                } actions: {
                    Button("Try again") { bootstrap = Self.makeStore() }
                        .buttonStyle(.borderedProminent)
                }
                .preferredColorScheme(.dark)
            }
        }
    }

    private static func makeStore() -> Result<ContentStore, Error> {
        let result: Result<ContentStore, Error> = Result {
            let schema = Schema([StoredContentItem.self, WorkspaceMetadata.self])
            #if DEBUG
            let inMemory = ProcessInfo.processInfo.arguments.contains("--ui-testing")
            #else
            let inMemory = false
            #endif
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
            let container = try ModelContainer(for: schema, configurations: [configuration])
            let store = try ContentStore(container: container)
            try store.seedIfNeeded()
            return store
        }
        ScheduleIntentAccess.shared.store = try? result.get()
        return result
    }
}
