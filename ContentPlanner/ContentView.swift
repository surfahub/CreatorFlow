import SwiftUI

private enum Ink {
    static let base = Color(red: 0.075, green: 0.075, blue: 0.09)
    static let panel = Color(red: 0.13, green: 0.13, blue: 0.15)
    static let stroke = Color(red: 0.25, green: 0.25, blue: 0.28)
    static let text = Color(red: 0.97, green: 0.96, blue: 0.94)
    static let muted = Color(red: 0.72, green: 0.71, blue: 0.74)
    static let coral = Color(red: 1, green: 0.47, blue: 0.44)
    static let violet = Color(red: 0.75, green: 0.69, blue: 1)
    static let amber = Color(red: 1, green: 0.78, blue: 0.41)
    static let mint = Color(red: 0.55, green: 0.88, blue: 0.73)

    static func status(_ stage: ContentStage) -> Color {
        switch stage {
        case .idea: violet
        case .draft: amber
        case .ready: coral
        case .published: mint
        }
    }
}

struct ContentView: View {
    let store: ContentStore
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(SchedulePreferences.self) private var schedulePreferences
    @State private var selectedID: UUID?
    @State private var editor: EditorRequest?
    @State private var error: String?
    @State private var deleteCandidate: UUID?

    var body: some View {
        Group {
            if let selectedID, let item = store.items.first(where: { $0.id == selectedID }) {
                detail(item)
            } else {
                dashboard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.base.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(item: $editor) { request in
            ContentEditor(item: request.itemID.flatMap { id in store.items.first { $0.id == id } }) { title, format, date, campaign, brief, caption in
                if let id = request.itemID {
                    guard let item = store.items.first(where: { $0.id == id }) else { throw ContentStoreError.missingItem }
                    try store.edit(item, title: title, format: format, campaign: campaign,
                                   scheduledAt: date, brief: brief, caption: caption)
                    revealEditedItem(id)
                } else {
                    let created = try store.create(title: title, format: format, campaign: campaign,
                                                   scheduledAt: date, brief: brief, caption: caption)
                    schedulePreferences.reveal(created)
                    selectedID = created.id
                }
            }
            .preferredColorScheme(.dark)
        }
        .alert("Couldn't update content", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: {
            Text(error ?? "")
        }
        .confirmationDialog("Delete this content permanently?", isPresented: Binding(
            get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } }
        ), titleVisibility: .visible, presenting: deleteCandidate) { id in
            Button("Delete content", role: .destructive) {
                perform {
                    guard let candidate = store.items.first(where: { $0.id == id }) else { throw ContentStoreError.missingItem }
                    try store.delete(candidate)
                    selectedID = nil
                }
                deleteCandidate = nil
            }
            Button("Cancel", role: .cancel) { deleteCandidate = nil }
        } message: { _ in
            Text("The entry and its preparation history will be removed from this device.")
        }
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                masthead
                if sizeClass == .regular {
                    HStack(alignment: .top, spacing: 30) {
                        VStack(alignment: .leading, spacing: 24) {
                            calendarCard
                            statusOverview
                        }
                        .frame(maxWidth: 320)
                        schedule
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    calendarCard
                    statusOverview
                    schedule
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 12)
            .padding(.bottom, 36)
            .frame(maxWidth: 1050)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("planner")
    }

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "sparkle")
                        .foregroundStyle(Ink.coral)
                        .accessibilityHidden(true)
                    Text("CREATORFLOW")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(Ink.text)
                }
                Spacer()
                Button {
                    editor = EditorRequest(itemID: nil)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Ink.base)
                        .frame(width: 48, height: 48)
                        .background(Ink.coral, in: Circle())
                }
                .accessibilityLabel("Add content")
                .accessibilityIdentifier("add-content")
            }
            Text("The editorial\ndesk.")
                .font(.system(size: 49, weight: .heavy, design: .serif))
                .foregroundStyle(Ink.text)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(Date.now.formatted(.dateTime.month(.wide).year()))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Ink.violet)
                Circle().fill(Ink.muted).frame(width: 4, height: 4)
                Text("Personal editorial calendar")
                    .font(.subheadline)
                    .foregroundStyle(Ink.muted)
            }
        }
    }

    private var calendarCard: some View {
        let days = (0..<7).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: .now)) }
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("THE NEXT 7 DAYS")
                    .font(.system(.caption2, design: .monospaced, weight: .bold))
                    .tracking(1)
                Spacer()
                Image(systemName: "calendar")
                    .font(.system(size: 18, weight: .semibold))
            }
            HStack(spacing: 3) {
                ForEach(days, id: \.self) { day in
                    let count = store.items.filter { Calendar.current.isDate($0.scheduledAt, inSameDayAs: day) }.count
                    VStack(spacing: 6) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption2.weight(.semibold))
                        Text(day.formatted(.dateTime.day()))
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        Circle()
                            .fill(count > 0 ? Ink.base : Color.black.opacity(0.14))
                            .frame(width: 6, height: 6)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Calendar.current.isDateInToday(day) ? Color.white.opacity(0.42) : .clear,
                                in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.formatted(date: .complete, time: .omitted)), \(count) planned")
                }
            }
        }
        .foregroundStyle(Ink.base)
        .padding(16)
        .background(Ink.violet, in: RoundedRectangle(cornerRadius: 17))
    }

    private var statusOverview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("PRODUCTION QUEUE", systemImage: "chart.bar.xaxis")
                .font(.system(.caption2, design: .monospaced, weight: .bold))
                .foregroundStyle(Ink.muted)
                .tracking(1)
            HStack(spacing: 0) {
                ForEach(ContentStage.allCases) { stage in
                    let count = store.items.filter { $0.stage == stage }.count
                    VStack(alignment: .leading, spacing: 6) {
                        Text(count.formatted())
                            .font(.system(.title, design: .monospaced, weight: .heavy))
                            .foregroundStyle(Ink.status(stage))
                        Text(stage.rawValue)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Ink.text)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.vertical, 12)
            Rectangle().fill(Ink.stroke).frame(height: 1)
        }
    }

    private var schedule: some View {
        @Bindable var preferences = schedulePreferences
        let groups = orderedGroups
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text("Schedule")
                    .font(.system(.title, design: .serif, weight: .bold))
                    .foregroundStyle(Ink.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(groups.reduce(0) { $0 + $1.items.count }) ITEMS")
                    .font(.system(.caption2, design: .monospaced, weight: .medium))
                    .foregroundStyle(Ink.muted)
            }
            Picker("Schedule stage", selection: $preferences.stage) {
                Text("All stages").tag(ContentStage?.none)
                ForEach(ContentStage.allCases) { stage in
                    Text(stage.rawValue).tag(Optional(stage))
                }
            }
            .pickerStyle(.menu)
            .tint(Ink.violet)
            .accessibilityIdentifier("schedule-stage-filter")
            if store.items.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "square.and.pencil")
                        .font(.title)
                        .foregroundStyle(Ink.coral)
                    Text("A clean slate.")
                        .font(.title2.bold())
                    Text("Plan your first story, reel or post. Your ideas stay here on this device.")
                        .font(.subheadline)
                        .foregroundStyle(Ink.muted)
                    Button("Plan content") { editor = EditorRequest(itemID: nil) }
                        .buttonStyle(StudioButtonStyle())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .studioPanel()
            } else if groups.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Label("No matching content", systemImage: "line.3.horizontal.decrease.circle")
                        .font(.headline)
                    Text("Choose another stage or show every scheduled entry.")
                        .font(.subheadline)
                        .foregroundStyle(Ink.muted)
                    Button("Show all stages") { schedulePreferences.stage = nil }
                        .buttonStyle(StudioButtonStyle())
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .studioPanel()
            } else {
                ForEach(groups, id: \.day) { group in
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(dayLabel(group.day))
                                .font(.system(.caption, design: .monospaced, weight: .bold))
                                .foregroundStyle(Ink.violet)
                                .tracking(0.6)
                            Rectangle().fill(Ink.stroke).frame(height: 1)
                        }
                        ForEach(group.items, id: \.id) { item in
                            Button { selectedID = item.id } label: { contentRow(item) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("open-content-\(item.title)")
                        }
                    }
                }
            }
        }
    }

    private func revealEditedItem(_ id: UUID) {
        if let fresh = store.items.first(where: { $0.id == id }) {
            schedulePreferences.reveal(fresh)
        }
    }

    private var orderedGroups: [ScheduleGroup] {
        let today = Calendar.current.startOfDay(for: Date.now)
        return schedulePreferences.visibleGroups(store.groups()).sorted { left, right in
            let lp = left.day < today, rp = right.day < today
            if lp != rp { return !lp }
            return lp ? left.day > right.day : left.day < right.day
        }
    }

    private func dayLabel(_ day: Date) -> String {
        let date = day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        if Calendar.current.isDateInToday(day) { return "TODAY / \(date.uppercased())" }
        if Calendar.current.isDateInTomorrow(day) { return "TOMORROW / \(date.uppercased())" }
        return date.uppercased()
    }

    private func contentRow(_ item: ContentItem) -> some View {
        HStack(alignment: .center, spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 11)
                    .fill(formatColor(item.format))
                    .frame(width: 56, height: 62)
                Image(systemName: formatSymbol(item.format))
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(Ink.base)
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(Ink.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(item.format.rawValue)  /  \(item.campaign.isEmpty ? "Personal" : item.campaign)")
                    .font(.caption)
                    .foregroundStyle(Ink.muted)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    stageDot(item.stage)
                    Text(item.stage.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Ink.status(item.stage))
                }
            }
            Spacer(minLength: 4)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Ink.muted)
                .accessibilityHidden(true)
        }
        .padding(12)
        .studioPanel()
        .accessibilityElement(children: .combine)
    }

    private func detail(_ item: ContentItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Button {
                        selectedID = nil
                    } label: {
                        Label("Calendar", systemImage: "arrow.left")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Ink.muted)
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("back-to-calendar")
                    Spacer()
                    ShareLink(item: shareText(item)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(Ink.violet)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Share creative brief")
                    .accessibilityIdentifier("share-brief")
                    if item.stage != .published {
                        Button {
                            editor = EditorRequest(itemID: item.id)
                        } label: {
                            Label("Edit", systemImage: "slider.horizontal.3")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Ink.coral)
                                .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("edit-content")
                    }
                }
                detailHeader(item)
                if sizeClass == .regular {
                    HStack(alignment: .top, spacing: 30) {
                        VStack(alignment: .leading, spacing: 22) {
                            captionCard(item)
                            briefCard(item)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 22) {
                            checklist(item)
                            workflow(item)
                            actions(item)
                        }
                        .frame(maxWidth: 340)
                    }
                } else {
                    captionCard(item)
                    checklist(item)
                    workflow(item)
                    briefCard(item)
                    actions(item)
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 36)
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("content-detail")
    }

    private func detailHeader(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(item.format.rawValue.uppercased(), systemImage: formatSymbol(item.format))
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .tracking(1)
                Spacer()
                Text(item.stage.rawValue.uppercased())
                    .font(.system(.caption2, design: .monospaced, weight: .bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(Ink.base.opacity(0.1), in: Capsule())
            }
            Text(item.title)
                .font(.system(size: 37, weight: .heavy, design: .serif))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "calendar")
                Text(item.scheduledAt.formatted(date: .abbreviated, time: .shortened))
                if !item.campaign.isEmpty {
                    Text("•")
                    Text(item.campaign)
                }
            }
            .font(.subheadline.weight(.medium))
        }
        .foregroundStyle(Ink.base)
        .padding(20)
        .background(formatColor(item.format), in: RoundedRectangle(cornerRadius: 17))
    }

    private func captionCard(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            eyebrow("CAPTION", symbol: "text.quote")
            Text(item.caption.isEmpty ? "No caption yet. Start with a hook." : item.caption)
                .font(.body)
                .foregroundStyle(item.caption.isEmpty ? Ink.muted : Ink.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .studioPanel()
    }

    private func briefCard(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            eyebrow("CREATIVE BRIEF", symbol: "lightbulb")
            Text(item.brief.isEmpty ? "No creative direction yet." : item.brief)
                .font(.subheadline)
                .foregroundStyle(item.brief.isEmpty ? Ink.muted : Ink.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .studioPanel()
    }

    private func checklist(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Preparation")
                    .font(.system(.title2, design: .serif, weight: .bold))
                    .foregroundStyle(Ink.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(item.completedSteps.count)/\(PrepStep.allCases.count)")
                    .font(.system(.headline, design: .monospaced, weight: .bold))
                    .foregroundStyle(Ink.amber)
            }
            HStack(spacing: 5) {
                ForEach(PrepStep.allCases) { step in
                    Capsule()
                        .fill(item.completedSteps.contains(step) ? Ink.amber : Ink.stroke)
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(Array(PrepStep.allCases.enumerated()), id: \.element) { index, step in
                    let done = item.completedSteps.contains(step)
                    Button {
                        perform {
                            try store.toggle(step, in: item)
                            revealEditedItem(item.id)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: done ? "checkmark.square.fill" : "square")
                                .font(.system(size: 23))
                                .foregroundStyle(done ? Ink.amber : Ink.muted)
                            Text(step.rawValue)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Ink.text)
                            Spacer()
                        }
                        .frame(minHeight: 46)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(item.stage == .published)
                    .accessibilityValue(done ? "Done" : "Not done")
                    .accessibilityIdentifier("checklist-\(index)")
                    if index < PrepStep.allCases.count - 1 {
                        Rectangle().fill(Ink.stroke).frame(height: 1)
                    }
                }
            }
        }
        .padding(16)
        .studioPanel()
    }

    private func workflow(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            eyebrow("WORKFLOW", symbol: "arrow.triangle.branch")
            HStack(spacing: 4) {
                ForEach(ContentStage.allCases) { stage in
                    Text(stage.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(stage == item.stage ? Ink.base : Ink.muted)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(stage == item.stage ? Ink.status(stage) : Ink.base, in: RoundedRectangle(cornerRadius: 6))
                        .accessibilityAddTraits(stage == item.stage ? .isSelected : [])
                }
            }
            if item.stage == .published {
                Label("Published • read-only record", systemImage: "checkmark.seal")
                    .font(.footnote)
                    .foregroundStyle(Ink.mint)
            } else {
                if item.stage == .draft && !item.canMarkReady {
                    Text("Finish the preparation checklist and caption before marking ready.")
                        .font(.footnote)
                        .foregroundStyle(Ink.muted)
                }
                ForEach(nextStages(item.stage)) { stage in
                    Button {
                        perform {
                            try store.transition(item, to: stage)
                            revealEditedItem(item.id)
                        }
                    } label: {
                        HStack {
                            Text(actionName(stage))
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(StudioButtonStyle(tint: Ink.status(stage)))
                    .disabled(stage == .ready && !item.canMarkReady)
                    .opacity(stage == .ready && !item.canMarkReady ? 0.45 : 1)
                    .accessibilityIdentifier("status-\(stage.rawValue.lowercased())")
                }
            }
        }
        .padding(16)
        .studioPanel()
    }

    private func actions(_ item: ContentItem) -> some View {
        Button(role: .destructive) { deleteCandidate = item.id } label: {
            Label("Delete content", systemImage: "trash")
                .font(.footnote)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(Ink.muted)
        }
        .accessibilityIdentifier("delete-content")
    }

    private func shareText(_ item: ContentItem) -> String {
        """
        \(item.title)
        \(item.format.rawValue) • \(item.stage.rawValue)
        Campaign: \(item.campaign.isEmpty ? "Personal" : item.campaign)
        Scheduled: \(item.scheduledAt.formatted(date: .complete, time: .shortened))

        Creative brief
        \(item.brief)

        Caption
        \(item.caption)
        """
    }

    private func nextStages(_ stage: ContentStage) -> [ContentStage] {
        switch stage {
        case .idea: [.draft]
        case .draft: [.ready, .idea]
        case .ready: [.published, .draft]
        case .published: []
        }
    }

    private func actionName(_ stage: ContentStage) -> String {
        switch stage {
        case .idea: "Return to idea"
        case .draft: "Move to draft"
        case .ready: "Mark ready"
        case .published: "Mark published"
        }
    }

    private func perform(_ change: () throws -> Void) {
        do { try change() }
        catch { self.error = error.localizedDescription }
    }
}

private struct EditorRequest: Identifiable {
    let id = UUID()
    let itemID: UUID?
}

private struct ContentEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var format: ContentFormat
    @State private var date: Date
    @State private var campaign: String
    @State private var brief: String
    @State private var caption: String
    @State private var error: String?
    let editing: Bool
    let save: (String, ContentFormat, Date, String, String, String) throws -> Void

    init(item: ContentItem?, save: @escaping (String, ContentFormat, Date, String, String, String) throws -> Void) {
        editing = item != nil
        _title = State(initialValue: item?.title ?? "")
        _format = State(initialValue: item?.format ?? .post)
        _date = State(initialValue: item?.scheduledAt ?? .now)
        _campaign = State(initialValue: item?.campaign ?? "")
        _brief = State(initialValue: item?.brief ?? "")
        _caption = State(initialValue: item?.caption ?? "")
        self.save = save
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text(editing ? "Refine the idea." : "Make something.")
                        .font(.system(.largeTitle, design: .serif, weight: .heavy))
                        .foregroundStyle(Ink.text)
                        .accessibilityAddTraits(.isHeader)
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("TITLE", symbol: "textformat")
                        TextField("Content title", text: $title)
                            .textFieldStyle(.plain)
                            .accessibilityIdentifier("content-title")
                    }
                    .editorField()
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("FORMAT", symbol: "rectangle.stack")
                        HStack(spacing: 8) {
                            ForEach(ContentFormat.allCases) { choice in
                                Button { format = choice } label: {
                                    Label(choice.rawValue, systemImage: formatSymbol(choice))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(format == choice ? Ink.base : Ink.muted)
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(format == choice ? formatColor(choice) : Ink.base,
                                                    in: RoundedRectangle(cornerRadius: 7))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(format == choice ? .isSelected : [])
                                .accessibilityIdentifier("format-\(choice.rawValue.lowercased())")
                            }
                        }
                    }
                    .editorField()
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("SCHEDULE", symbol: "calendar")
                        DatePicker("Date and time", selection: $date)
                            .tint(Ink.coral)
                            .accessibilityIdentifier("content-date")
                    }
                    .editorField()
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("CAMPAIGN", symbol: "tag")
                        TextField("Campaign or series", text: $campaign)
                            .textFieldStyle(.plain)
                            .accessibilityIdentifier("content-campaign")
                    }
                    .editorField()
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("CREATIVE BRIEF", symbol: "lightbulb")
                        TextField("Direction, audience, goal…", text: $brief, axis: .vertical)
                            .lineLimit(3...7)
                            .textFieldStyle(.plain)
                            .accessibilityIdentifier("content-brief")
                    }
                    .editorField()
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("CAPTION", symbol: "text.quote")
                        TextField("Hook, story, call to action…", text: $caption, axis: .vertical)
                            .lineLimit(4...9)
                            .textFieldStyle(.plain)
                            .accessibilityIdentifier("content-caption")
                    }
                    .editorField()
                    Button(action: commit) {
                        Label("Save content", systemImage: "checkmark")
                    }
                    .buttonStyle(StudioButtonStyle())
                    .accessibilityIdentifier("save-content-bottom")
                }
                .padding(20)
                .padding(.bottom, 24)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .background(Ink.base)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(Ink.muted)
                        .accessibilityIdentifier("cancel-editor")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: commit)
                        .fontWeight(.semibold)
                        .tint(Ink.coral)
                        .accessibilityIdentifier("save-content")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .alert("Check your content", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func commit() {
        do {
            try save(title, format, date, campaign, brief, caption)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

private func eyebrow(_ title: String, symbol: String) -> some View {
    Label(title, systemImage: symbol)
        .font(.system(.caption2, design: .monospaced, weight: .bold))
        .foregroundStyle(Ink.muted)
        .tracking(0.6)
}

private func stageDot(_ stage: ContentStage) -> some View {
    Circle().fill(Ink.status(stage)).frame(width: 7, height: 7)
        .accessibilityHidden(true)
}

private func formatColor(_ format: ContentFormat) -> Color {
    switch format {
    case .post: Ink.coral
    case .reel: Ink.violet
    case .story: Ink.amber
    }
}

private func formatSymbol(_ format: ContentFormat) -> String {
    switch format {
    case .post: "photo"
    case .reel: "play.rectangle"
    case .story: "rectangle.dashed"
    }
}

private struct StudioButtonStyle: ButtonStyle {
    var tint: Color = Ink.coral

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Ink.base)
            .font(.subheadline.weight(.bold))
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(tint.opacity(configuration.isPressed ? 0.75 : 1), in: RoundedRectangle(cornerRadius: 9))
    }
}

private extension View {
    func studioPanel() -> some View {
        background(Ink.panel, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Ink.stroke, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }

    func editorField() -> some View {
        foregroundStyle(Ink.text)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .studioPanel()
    }
}
