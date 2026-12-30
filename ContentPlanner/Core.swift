import Foundation
import Observation
import SwiftData

enum ContentFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    case post = "Post", reel = "Reel", story = "Story"
    var id: Self { self }
}

enum ContentStage: String, CaseIterable, Identifiable, Codable, Sendable {
    case idea = "Idea", draft = "Draft", ready = "Ready", published = "Published"
    var id: Self { self }
}

enum PrepStep: String, CaseIterable, Identifiable, Codable, Sendable {
    case copyReviewed = "Caption reviewed"
    case visualsReady = "Visuals prepared"
    case linksChecked = "Details checked"
    var id: Self { self }

    fileprivate var bit: Int {
        switch self {
        case .copyReviewed: 1
        case .visualsReady: 2
        case .linksChecked: 4
        }
    }
    fileprivate static var allBits: Int { allCases.reduce(0) { $0 | $1.bit } }
}

@Model
final class StoredContentItem {
    @Attribute(.unique) fileprivate(set) var id: UUID
    fileprivate(set) var title: String
    fileprivate(set) var campaign: String
    fileprivate(set) var scheduledAt: Date
    fileprivate(set) var brief: String
    fileprivate(set) var caption: String
    fileprivate(set) var publishedAt: Date?
    fileprivate var formatValue: String
    fileprivate var stageValue: String
    fileprivate var prepMask: Int

    var format: ContentFormat { ContentFormat(rawValue: formatValue) ?? .post }
    var stage: ContentStage { ContentStage(rawValue: stageValue) ?? .idea }
    var completedSteps: [PrepStep] { PrepStep.allCases.filter { prepMask & $0.bit != 0 } }
    var canMarkReady: Bool {
        !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && completedSteps.count == PrepStep.allCases.count
    }

    fileprivate init(draft: ContentDraft, stage: ContentStage = .idea, prepMask: Int = 0, publishedAt: Date? = nil) {
        id = UUID()
        title = draft.title
        campaign = draft.campaign
        scheduledAt = draft.scheduledAt
        brief = draft.brief
        caption = draft.caption
        formatValue = draft.format.rawValue
        stageValue = stage.rawValue
        self.prepMask = prepMask
        self.publishedAt = publishedAt
    }
}

// A durable marker is committed together with the first demo fixtures. Empty
// workspaces are intentionally valid and never trigger reseeding on relaunch.
@Model
final class WorkspaceMetadata {
    @Attribute(.unique) fileprivate(set) var key: String

    fileprivate init(key: String) {
        self.key = key
    }
}

// The UI holds immutable value snapshots, never SwiftData managed objects.
// A failed transaction can reset managed backing data without invalidating a view.
struct ContentItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let title: String
    let campaign: String
    let scheduledAt: Date
    let brief: String
    let caption: String
    let publishedAt: Date?
    let format: ContentFormat
    let stage: ContentStage
    let completedSteps: [PrepStep]

    var canMarkReady: Bool {
        !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && completedSteps.count == PrepStep.allCases.count
    }

    fileprivate init(_ record: StoredContentItem) {
        id = record.id
        title = record.title
        campaign = record.campaign
        scheduledAt = record.scheduledAt
        brief = record.brief
        caption = record.caption
        publishedAt = record.publishedAt
        format = record.format
        stage = record.stage
        completedSteps = record.completedSteps
    }
}

enum ContentStoreError: LocalizedError, Equatable {
    case invalidTitle, invalidCampaign, invalidBrief, invalidCaption, invalidDate
    case notReady, invalidTransition, publishedReadOnly, missingItem, invalidSavedData
    var errorDescription: String? {
        switch self {
        case .invalidTitle: "Enter a title between 1 and 100 characters."
        case .invalidCampaign: "Keep the campaign to 80 characters or less."
        case .invalidBrief: "Keep the brief to 2,000 characters or less."
        case .invalidCaption: "Keep the caption to 4,000 characters or less."
        case .invalidDate: "Choose a valid scheduled date."
        case .notReady: "Write a caption and complete every preparation step first."
        case .invalidTransition: "Move through the editorial stages in order."
        case .publishedReadOnly: "Published entries cannot be edited or moved to another stage."
        case .missingItem: "This entry no longer exists."
        case .invalidSavedData: "Saved content cannot be read safely."
        }
    }
}

fileprivate struct ContentDraft: Equatable {
    let title: String
    let format: ContentFormat
    let campaign: String
    let scheduledAt: Date
    let brief: String
    let caption: String

    init(title: String, format: ContentFormat, campaign: String, scheduledAt: Date, brief: String, caption: String) throws {
        let trim: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        self.title = trim(title)
        self.format = format
        self.campaign = trim(campaign)
        self.scheduledAt = scheduledAt
        self.brief = trim(brief)
        self.caption = trim(caption)
        guard (1...100).contains(self.title.count) else { throw ContentStoreError.invalidTitle }
        guard self.campaign.count <= 80 else { throw ContentStoreError.invalidCampaign }
        guard self.brief.count <= 2000 else { throw ContentStoreError.invalidBrief }
        guard self.caption.count <= 4000 else { throw ContentStoreError.invalidCaption }
        guard scheduledAt.timeIntervalSinceReferenceDate.isFinite else { throw ContentStoreError.invalidDate }
    }
}

// Pure helper; calendar and time zone belong to the caller, not global state.
// Groups sorted by civil day; original input order retained inside each group.
enum ScheduleGrouping {
    static func indicesByDay(dates: [Date], calendar: Calendar) -> [(day: Date, indices: [Int])] {
        let days = Dictionary(grouping: dates.indices) { calendar.startOfDay(for: dates[$0]) }
        return days.keys.sorted().map { day in (day, days[day, default: []].sorted()) }
    }
}

struct ScheduleGroup: Identifiable {
    let day: Date
    let items: [ContentItem]
    var id: Date { day }
}

/// One presentation preference per app, independent of the SwiftData schema.
@MainActor @Observable
final class SchedulePreferences {
    static let stageKey = "CreatorFlow.schedule.stage.v1"
    @ObservationIgnored private let defaults: UserDefaults?

    var stage: ContentStage? {
        didSet {
            guard stage != oldValue else { return }
            if let stage { defaults?.set(stage.rawValue, forKey: Self.stageKey) }
            else { defaults?.removeObject(forKey: Self.stageKey) }
        }
    }

    init(defaults: UserDefaults? = .standard) {
        self.defaults = defaults
        stage = defaults?.string(forKey: Self.stageKey).flatMap(ContentStage.init(rawValue:))
    }

    static func forApp() -> SchedulePreferences {
        #if DEBUG
        // Hosted/UI tests must not read or change the person's real preferences.
        if ProcessInfo.processInfo.arguments.contains("--ui-testing")
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            return SchedulePreferences(defaults: nil)
        }
        #endif
        return SchedulePreferences()
    }

    func includes(_ item: ContentItem) -> Bool {
        stage == nil || item.stage == stage
    }

    func visibleGroups(_ groups: [ScheduleGroup]) -> [ScheduleGroup] {
        groups.compactMap { group in
            let visible = group.items.filter { includes($0) }
            return visible.isEmpty ? nil : ScheduleGroup(day: group.day, items: visible)
        }
    }

    /// After a successful creation or workflow edit, keep the affected item
    /// visible rather than leaving a newly selected detail outside the filter.
    func reveal(_ item: ContentItem) {
        if !includes(item) { stage = nil }
    }
}

@MainActor
@Observable
final class ContentStore {
    private(set) var items: [ContentItem] = []
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let save: (ModelContext) throws -> Void

    init(container: ModelContainer, calendar: Calendar = .current, now: @escaping () -> Date = Date.init,
         save: @escaping (ModelContext) throws -> Void = { try $0.save() }) throws {
        self.container = container
        self.context = ModelContext(container)
        self.calendar = calendar
        self.now = now
        self.save = save
        context.autosaveEnabled = false
        items = try validatedSnapshots()
    }

    private func fetchRecords() throws -> [StoredContentItem] {
        try context.fetch(FetchDescriptor<StoredContentItem>(sortBy: [SortDescriptor(\.scheduledAt), SortDescriptor(\.title)]))
    }

    private func validatedSnapshots() throws -> [ContentItem] {
        let records = try fetchRecords()
        for item in records {
            guard let format = ContentFormat(rawValue: item.formatValue),
                  let stage = ContentStage(rawValue: item.stageValue),
                  (try? ContentDraft(title: item.title, format: format, campaign: item.campaign, scheduledAt: item.scheduledAt, brief: item.brief, caption: item.caption)) != nil,
                  item.prepMask & ~PrepStep.allBits == 0,
                  stage != .ready && stage != .published || item.canMarkReady,
                  (stage == .published) == (item.publishedAt != nil),
                  item.publishedAt?.timeIntervalSinceReferenceDate.isFinite ?? true
            else { throw ContentStoreError.invalidSavedData }
        }
        return records.map(ContentItem.init)
    }

    private func transact<T>(_ change: () throws -> T) throws -> T {
        do {
            let result = try change()
            let committedValues = try validatedSnapshots()
            try save(context)
            items = committedValues
            return result
        } catch {
            context.rollback()
            // The observable values were never changed and remain valid.
            throw error
        }
    }

    private func requireRecord(_ snapshot: ContentItem) throws -> StoredContentItem {
        guard let record = try fetchRecords().first(where: { $0.id == snapshot.id }) else { throw ContentStoreError.missingItem }
        return record
    }

    private func requireEditable(_ snapshot: ContentItem) throws -> StoredContentItem {
        let record = try requireRecord(snapshot)
        guard record.stage != .published else { throw ContentStoreError.publishedReadOnly }
        return record
    }

    func groups() -> [ScheduleGroup] {
        ScheduleGrouping.indicesByDay(dates: items.map(\.scheduledAt), calendar: calendar)
            .map { ScheduleGroup(day: $0.day, items: $0.indices.map { items[$0] }) }
    }

    /// Calendar-day window uses the same session calendar and injected clock as the store.
    /// Intents return only a count, independent of presentation filters.
    func upcomingUnpublishedCount() throws -> Int {
        let today = calendar.startOfDay(for: now())
        guard let end = calendar.date(byAdding: .day, value: 7, to: today) else {
            throw ScheduleIntentError.calendarUnavailable
        }
        return items.count { item in
            item.stage != .published && item.scheduledAt >= today && item.scheduledAt < end
        }
    }

    @discardableResult
    func create(title: String, format: ContentFormat, campaign: String, scheduledAt: Date, brief: String, caption: String) throws -> ContentItem {
        let draft = try ContentDraft(title: title, format: format, campaign: campaign, scheduledAt: scheduledAt, brief: brief, caption: caption)
        return try transact {
            let record = StoredContentItem(draft: draft)
            context.insert(record)
            return ContentItem(record)
        }
    }

    func edit(_ snapshot: ContentItem, title: String, format: ContentFormat, campaign: String, scheduledAt: Date, brief: String, caption: String) throws {
        let item = try requireEditable(snapshot)
        let draft = try ContentDraft(title: title, format: format, campaign: campaign, scheduledAt: scheduledAt, brief: brief, caption: caption)
        let changedContent = draft.title != item.title || draft.format != item.format || draft.campaign != item.campaign || draft.brief != item.brief || draft.caption != item.caption
        guard changedContent || draft.scheduledAt != item.scheduledAt else { return }
        try transact {
            item.title = draft.title
            item.formatValue = draft.format.rawValue
            item.campaign = draft.campaign
            item.scheduledAt = draft.scheduledAt
            item.brief = draft.brief
            item.caption = draft.caption
            if changedContent {
                item.prepMask = 0
                if item.stage == .ready { item.stageValue = ContentStage.draft.rawValue }
            }
        }
    }

    func toggle(_ step: PrepStep, in snapshot: ContentItem) throws {
        let item = try requireEditable(snapshot)
        try transact {
            item.prepMask ^= step.bit
            if item.stage == .ready && !item.canMarkReady {
                item.stageValue = ContentStage.draft.rawValue
            }
        }
    }

    func transition(_ snapshot: ContentItem, to stage: ContentStage) throws {
        let item = try requireEditable(snapshot)
        guard item.stage != stage else { return }
        switch (item.stage, stage) {
        case (.idea, .draft), (.draft, .idea), (.ready, .draft):
            break
        case (.draft, .ready), (.ready, .published):
            guard item.canMarkReady else { throw ContentStoreError.notReady }
        default:
            throw ContentStoreError.invalidTransition
        }
        try transact {
            item.stageValue = stage.rawValue
            if stage == .published { item.publishedAt = now() }
        }
    }

    func delete(_ snapshot: ContentItem) throws {
        let item = try requireRecord(snapshot)
        try transact { context.delete(item) }
    }

    func seedIfNeeded() throws {
        let marker = "initial-demo-fixtures-v1"
        let metadata = try context.fetch(FetchDescriptor<WorkspaceMetadata>())
        guard !metadata.contains(where: { $0.key == marker }) else { return }
        if !items.isEmpty {
            try transact { context.insert(WorkspaceMetadata(key: marker)) }
            return
        }
        let today = calendar.startOfDay(for: now())
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }
        let fixtures: [(ContentDraft, ContentStage, Int, Date?)] = [
            (try ContentDraft(title: "Record finds", format: .post, campaign: "Record Room", scheduledAt: day(0), brief: "A fictional roundup of recent vinyl discoveries.", caption: "A few records, a little curiosity, and a new groove to explore."), .draft, PrepStep.copyReviewed.bit, nil),
            (try ContentDraft(title: "Three 45s, one sunny groove", format: .reel, campaign: "Record Room", scheduledAt: day(1), brief: "Illustrative reel for a hypothetical vinyl session at Groove Garden, a fictional venue.", caption: "Three little records, one big sunny groove. Make room for a little funk."), .ready, PrepStep.allBits, nil),
            (try ContentDraft(title: "Behind the decks", format: .story, campaign: "Vinyl Journal", scheduledAt: day(3), brief: "Sketch a fictional story about preparing a vinyl session at Golden Hour Café, an illustrative venue.", caption: ""), .idea, 0, nil),
            (try ContentDraft(title: "Mix of the week", format: .post, campaign: "Vinyl Journal", scheduledAt: day(-1), brief: "An example of manually recorded publication history.", caption: "A fictional weekly mix concept, built around warm sounds and curious finds."), .published, PrepStep.allBits, day(-1))
        ]
        try transact {
            for (draft, stage, mask, publishedAt) in fixtures {
                context.insert(StoredContentItem(draft: draft, stage: stage, prepMask: mask, publishedAt: publishedAt))
            }
            context.insert(WorkspaceMetadata(key: marker))
        }
    }
}
