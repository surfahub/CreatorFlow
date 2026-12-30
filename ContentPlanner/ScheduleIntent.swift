import AppIntents
import Foundation

enum ScheduleIntentError: LocalizedError {
    case workspaceUnavailable
    case calendarUnavailable

    var errorDescription: String? {
        switch self {
        case .workspaceUnavailable:
            "CreatorFlow's workspace is unavailable. Open the app and try again."
        case .calendarUnavailable:
            "CreatorFlow couldn't determine the upcoming schedule."
        }
    }
}

/// The intent can access only the currently bootstrapped app-process store.
/// No independent SwiftData container, database read, or background writer.
@MainActor
final class ScheduleIntentAccess {
    static let shared = ScheduleIntentAccess()
    weak var store: ContentStore?

    func upcomingCount() throws -> Int {
        guard let store else { throw ScheduleIntentError.workspaceUnavailable }
        return try store.upcomingUnpublishedCount()
    }
}

struct UpcomingScheduleCountIntent: AppIntent {
    static let title: LocalizedStringResource = "Upcoming Content Count"
    static let description = IntentDescription("Count unpublished content planned for today and the next six calendar days. Does not return titles, captions or drafts.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresLocalDeviceAuthentication

    // Backward-compatible foreground behavior for the iOS 17/macOS 14 target.
    static let openAppWhenRun = true

    @available(iOS 26.0, macOS 26.0, *)
    static var supportedModes: IntentModes { .foreground(.immediate) }

    private let accessOverride: ScheduleIntentAccess?
    init() { accessOverride = nil }

    // Local deterministic tests can inject an isolated in-memory workspace.
    init(access: ScheduleIntentAccess) { accessOverride = access }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let count = try (accessOverride ?? ScheduleIntentAccess.shared).upcomingCount()
        return .result(value: count, dialog: "Unpublished entries planned for the next seven days, including today: \(count).")
    }
}

struct CreatorFlowShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: UpcomingScheduleCountIntent(),
                    phrases: ["Count upcoming content in \(.applicationName)"],
                    shortTitle: "Upcoming Content Count",
                    systemImageName: "calendar.badge.clock")
    }
}
