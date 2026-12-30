import AppIntents
import Foundation
import SwiftData
import Testing
@testable import ContentPlanner

@Suite @MainActor
struct ContentPlannerTests {
    private let fixedDate = Date(timeIntervalSince1970: 1_800_000_000)

    private func memoryStore(save: @escaping (ModelContext) throws -> Void = { try $0.save() }) throws -> ContentStore {
        let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        return try ContentStore(container: container, calendar: utc, now: { fixedDate }, save: save)
    }

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private func makeItem(_ store: ContentStore, caption: String = "A fictional caption") throws -> ContentItem {
        try store.create(title: "Sample", format: .reel, campaign: "Demo", scheduledAt: fixedDate, brief: "Brief", caption: caption)
    }

    private func current(_ item: ContentItem, in store: ContentStore) throws -> ContentItem {
        try #require(store.items.first { $0.id == item.id })
    }

    private func ready(_ item: ContentItem, store: ContentStore) throws {
        try store.transition(item, to: .draft)
        for step in PrepStep.allCases { try store.toggle(step, in: item) }
        try store.transition(item, to: .ready)
    }

    @Test func seedIsIdempotentAndAllStagesPresent() throws {
        let store = try memoryStore()
        try store.seedIfNeeded()
        let ids = Set(store.items.map(\.id))
        try store.seedIfNeeded()
        #expect(store.items.count == 4)
        #expect(Set(store.items.map(\.id)) == ids)
        #expect(Set(store.items.map(\.stage)) == Set(ContentStage.allCases))
    }

    @Test func validationRejectsBlankTitleAndOversizedCaption() throws {
        let store = try memoryStore()
        #expect(throws: ContentStoreError.invalidTitle) {
            try store.create(title: " \n ", format: .post, campaign: "", scheduledAt: fixedDate, brief: "", caption: "")
        }
        #expect(throws: ContentStoreError.invalidCaption) {
            try makeItem(store, caption: String(repeating: "x", count: 4001))
        }
        #expect(store.items.isEmpty)
    }

    @Test func cannotSkipWorkflowOrReadyWithoutCaptionAndChecklist() throws {
        let store = try memoryStore()
        let item = try makeItem(store, caption: " ")
        #expect(throws: ContentStoreError.invalidTransition) { try store.transition(item, to: .published) }
        try store.transition(item, to: .draft)
        #expect(throws: ContentStoreError.notReady) { try store.transition(item, to: .ready) }
        for step in PrepStep.allCases { try store.toggle(step, in: item) }
        #expect(throws: ContentStoreError.notReady) { try store.transition(item, to: .ready) }
        #expect(try current(item, in: store).stage == .draft)
        #expect(try current(item, in: store).completedSteps.count == 3)
    }

    @Test func uncheckingReadyDemotesAndCanRecover() throws {
        let store = try memoryStore()
        let item = try makeItem(store)
        try ready(item, store: store)
        try store.toggle(.visualsReady, in: item)
        #expect(try current(item, in: store).stage == .draft)
        #expect(try !current(item, in: store).canMarkReady)
        try store.toggle(.visualsReady, in: item)
        try store.transition(item, to: .ready)
        #expect(try current(item, in: store).stage == .ready)
    }

    @Test func editingContentInvalidatesChecklistButReschedulingPreservesIt() throws {
        let store = try memoryStore()
        let item = try makeItem(store)
        try ready(item, store: store)
        let id = item.id
        let newDate = fixedDate.addingTimeInterval(86400)
        try store.edit(item, title: item.title, format: item.format, campaign: item.campaign, scheduledAt: newDate, brief: item.brief, caption: item.caption)
        #expect(try current(item, in: store).id == id)
        #expect(try current(item, in: store).scheduledAt == newDate)
        #expect(try current(item, in: store).stage == .ready)
        #expect(try current(item, in: store).completedSteps == PrepStep.allCases)
        try store.edit(item, title: item.title, format: item.format, campaign: item.campaign, scheduledAt: newDate, brief: item.brief, caption: "Revised caption")
        #expect(try current(item, in: store).stage == .draft)
        #expect(try current(item, in: store).completedSteps.isEmpty)
        #expect(try current(item, in: store).caption == "Revised caption")
    }

    @Test func publishedIsManualTerminalAndRetainsExplicitTimestamp() throws {
        let store = try memoryStore()
        let item = try makeItem(store)
        try ready(item, store: store)
        try store.transition(item, to: .published)
        #expect(try current(item, in: store).publishedAt == fixedDate)
        #expect(throws: ContentStoreError.publishedReadOnly) { try store.transition(item, to: .draft) }
        #expect(throws: ContentStoreError.publishedReadOnly) { try store.toggle(.copyReviewed, in: item) }
        #expect(throws: ContentStoreError.publishedReadOnly) {
            try store.edit(item, title: "New", format: .post, campaign: "", scheduledAt: fixedDate, brief: "", caption: "")
        }
        #expect(try current(item, in: store).stage == .published)
        try store.delete(item)
        #expect(store.items.isEmpty)
    }

    @Test func groupingUsesInjectedCalendarCivilDaysIncludingDST() throws {
        let parser = ISO8601DateFormatter()
        let dates = try [
            #require(parser.date(from: "2026-03-08T04:59:00Z")),
            #require(parser.date(from: "2026-03-08T05:00:00Z")),
            #require(parser.date(from: "2026-03-09T03:59:00Z")),
            #require(parser.date(from: "2026-03-09T04:00:00Z"))
        ]
        var ny = utc
        ny.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let grouped = ScheduleGrouping.indicesByDay(dates: dates, calendar: ny)
        #expect(grouped.map(\.indices) == [[0], [1, 2], [3]])
        #expect(grouped[2].day.timeIntervalSince(grouped[1].day) == 23 * 3600)
        #expect(ScheduleGrouping.indicesByDay(dates: [], calendar: ny).isEmpty)
    }

    @Test func failedSaveRollsBackInsertAndExistingMutation() throws {
        struct SimulatedSaveFailure: Error {}
        var fail = false
        let store = try memoryStore(save: { context in
            if fail { throw SimulatedSaveFailure() }
            try context.save()
        })
        let item = try makeItem(store)
        try store.transition(item, to: .draft)
        let itemID = item.id
        fail = true
        #expect(throws: SimulatedSaveFailure.self) { try store.toggle(.copyReviewed, in: item) }
        #expect(throws: SimulatedSaveFailure.self) { try makeItem(store) }
        #expect(store.items.count == 1)
        let restored = try #require(store.items.first)
        #expect(restored.id == itemID)
        #expect(restored.stage == .draft)
        #expect(restored.completedSteps.isEmpty)
        #expect(item.stage == .idea) // original value survives rollback/reset unchanged
        fail = false
        try store.toggle(.copyReviewed, in: restored)
        #expect(try current(restored, in: store).completedSteps == [.copyReviewed])
    }

    @Test func diskReopenRetainsRescheduledReadyReelAndIdentity() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("ContentPlanner.store")
        let configuration = ModelConfiguration(url: url)
        let newDate = fixedDate.addingTimeInterval(3 * 86400)
        let id: UUID
        do {
            let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: configuration)
            let store = try ContentStore(container: container, calendar: utc, now: { fixedDate })
            try store.seedIfNeeded()
            let reel = try #require(store.items.first { $0.format == .reel })
            id = reel.id
            try store.edit(reel, title: reel.title, format: reel.format, campaign: reel.campaign, scheduledAt: newDate, brief: reel.brief, caption: reel.caption)
            #expect(store.groups().contains { $0.day == utc.startOfDay(for: newDate) && $0.items.contains { $0.id == id } })
        }
        do {
            let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: configuration)
            let store = try ContentStore(container: container, calendar: utc, now: { fixedDate })
            let reel = try #require(store.items.first { $0.id == id })
            #expect(reel.title == "Three 45s, one sunny groove")
            #expect(reel.caption == "Three little records, one big sunny groove. Make room for a little funk.")
            #expect(reel.completedSteps == PrepStep.allCases)
            #expect(reel.stage == .ready)
            #expect(reel.scheduledAt == newDate)
            let draft = try #require(store.items.first { $0.stage == .draft })
            try store.delete(draft)
        }
        do {
            let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: configuration)
            let store = try ContentStore(container: container, calendar: utc)
            #expect(store.items.count == 3)
            #expect(store.items.contains { $0.id == id })
        }
    }
    @Test func deletedDemoWorkspaceStaysEmptyAcrossReopenAndSeedCall() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let configuration = ModelConfiguration(url: directory.appendingPathComponent("EmptyWorkspace.store"))
        do {
            let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: configuration)
            let store = try ContentStore(container: container, calendar: utc, now: { fixedDate })
            try store.seedIfNeeded()
            #expect(store.items.count == 4)
            for item in store.items { try store.delete(item) }
            #expect(store.items.isEmpty)
        }
        do {
            let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: configuration)
            let store = try ContentStore(container: container, calendar: utc, now: { fixedDate })
            try store.seedIfNeeded()
            #expect(store.items.isEmpty)
            let created = try makeItem(store)
            #expect(store.items.map(\.id) == [created.id])
        }
    }


    @Test func schedulePreferencePersistsInIsolatedDefaultsAndResetsToAll() throws {
        let suite = "CreatorFlow.ScheduleTests." + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = SchedulePreferences(defaults: defaults)
        #expect(preferences.stage == nil)
        preferences.stage = .ready
        let reopenedDefaults = try #require(UserDefaults(suiteName: suite))
        let reopened = SchedulePreferences(defaults: reopenedDefaults)
        #expect(reopened.stage == .ready)
        reopened.stage = nil
        #expect(SchedulePreferences(defaults: defaults).stage == nil)
        #expect(defaults.object(forKey: SchedulePreferences.stageKey) == nil)
        defaults.set("unknown-future-stage", forKey: SchedulePreferences.stageKey)
        #expect(SchedulePreferences(defaults: defaults).stage == nil)
    }

    @Test func filteredSchedulePreservesUUIDAcrossRescheduleAndDropsEmptyDays() throws {
        let store = try memoryStore()
        let first = try makeItem(store)
        let second = try store.create(title: "Second", format: .post, campaign: "",
            scheduledAt: fixedDate.addingTimeInterval(86400), brief: "", caption: "Caption")
        try store.transition(second, to: .draft)
        let preferences = SchedulePreferences(defaults: nil)
        #expect(preferences.visibleGroups(store.groups()).flatMap(\.items).map(\.id) == [first.id, second.id])
        preferences.stage = .idea
        #expect(preferences.visibleGroups(store.groups()).count == 1)
        let selectedID = first.id
        let movedDate = fixedDate.addingTimeInterval(86400 * 3)
        try store.edit(first, title: first.title, format: first.format, campaign: first.campaign,
                       scheduledAt: movedDate, brief: first.brief, caption: first.caption)
        let movedGroups = preferences.visibleGroups(store.groups())
        #expect(movedGroups.count == 1)
        #expect(movedGroups.first?.day == utc.startOfDay(for: movedDate))
        #expect(movedGroups.first?.items.first?.id == selectedID)
        #expect(preferences.stage == .idea)
        #expect(store.items.count == 2)
        preferences.stage = nil
        #expect(preferences.visibleGroups(store.groups()).flatMap(\.items).map(\.id) == [second.id, selectedID])
    }

    @Test func revealingEditedItemClearsOnlyIncompatibleFilter() throws {
        let store = try memoryStore()
        let item = try makeItem(store)
        let preferences = SchedulePreferences(defaults: nil)
        preferences.stage = .idea
        preferences.reveal(item)
        #expect(preferences.stage == .idea)
        try store.transition(item, to: .draft)
        let updated = try current(item, in: store)
        preferences.reveal(updated)
        #expect(preferences.stage == nil)
        #expect(preferences.visibleGroups(store.groups()).flatMap(\.items).map(\.id) == [item.id])
    }


    @Test func upcomingCountUsesCivilDaysAndExcludesPublished() throws {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = try #require(TimeZone(identifier: "America/Chicago"))
        // March 14, 2027 crosses the daylight-saving boundary in this seven-day window.
        let now = try #require(local.date(from: DateComponents(year: 2027, month: 3, day: 12, hour: 10)))
        let today = local.startOfDay(for: now)
        let end = try #require(local.date(byAdding: .day, value: 7, to: today))
        let container = try ModelContainer(for: StoredContentItem.self, WorkspaceMetadata.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let store = try ContentStore(container: container, calendar: local, now: { now })
        func add(_ date: Date) throws -> ContentItem {
            try store.create(title: "Synthetic plan", format: .post, campaign: "", scheduledAt: date, brief: "", caption: "Synthetic")
        }
        _ = try add(today.addingTimeInterval(-1))
        _ = try add(today)
        _ = try add(end.addingTimeInterval(-1))
        _ = try add(end)
        let published = try add(today)
        try ready(published, store: store)
        try store.transition(published, to: .published)
        #expect(end.timeIntervalSince(today) == 7 * 86_400 - 3_600)
        #expect(try store.upcomingUnpublishedCount() == 2)
    }

    @Test func directIntentReturnsOnlyCountReflectingCurrentCommittedStore() async throws {
        let store = try memoryStore()
        let access = ScheduleIntentAccess()
        access.store = store
        try store.seedIfNeeded()
        let before = store.items
        let intent = UpcomingScheduleCountIntent(access: access)
        let initial = try await intent.perform()
        #expect(initial.value == 3)
        #expect(store.items == before)
        let item = try #require(store.items.first { $0.stage == .ready })
        try store.transition(item, to: .published)
        let updated = try await intent.perform()
        #expect(updated.value == 2)
        // A presentation filter is unrelated to this aggregate.
        let preference = SchedulePreferences(defaults: nil)
        preference.stage = .published
        #expect(preference.visibleGroups(store.groups()).flatMap(\.items).count == 2)
        #expect(try await intent.perform().value == 2)
    }

    @Test func directIntentFailsWhenWorkspaceUnavailableRatherThanReturningZero() async throws {
        let access = ScheduleIntentAccess()
        let intent = UpcomingScheduleCountIntent(access: access)
        await #expect(throws: ScheduleIntentError.self) { try await intent.perform() }
        let store = try memoryStore()
        access.store = store
        #expect(try await intent.perform().value == 0)
        access.store = nil
        await #expect(throws: ScheduleIntentError.self) { try await intent.perform() }
    }
}
