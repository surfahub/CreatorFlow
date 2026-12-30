import SwiftData
import SwiftUI

@main
@MainActor
struct MacContentPlannerApp: App {
    @State private var bootstrap: Result<ContentStore, Error>
    @State private var schedulePreferences = SchedulePreferences.forApp()

    init() {
        _bootstrap = State(initialValue: Self.makeStore())
    }

    var body: some Scene {
        WindowGroup("CreatorFlow") {
            Group {
                switch bootstrap {
                case .success(let store):
                    MacContentView(store: store)
                    .environment(schedulePreferences)
                case .failure:
                    ContentUnavailableView {
                        Label("Workspace unavailable", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text("CreatorFlow could not open its local workspace. Existing files have not been deleted by this error.")
                    } actions: {
                        Button("Try again") { bootstrap = Self.makeStore() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .frame(minWidth: 760, minHeight: 540)
            .preferredColorScheme(.dark)
        }
        .defaultSize(width: 1220, height: 820)
        .windowResizability(.contentMinSize)
    }

    private static func makeStore() -> Result<ContentStore, Error> {
        let result: Result<ContentStore, Error> = Result {
            let schema = Schema([StoredContentItem.self, WorkspaceMetadata.self])
            #if DEBUG
            let inMemory = ProcessInfo.processInfo.arguments.contains("--ui-testing")
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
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
