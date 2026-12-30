#if os(macOS)
import SwiftUI

private enum MacInk {
    static let base = Color(red: 0.075, green: 0.075, blue: 0.09)
    static let panel = Color(red: 0.13, green: 0.13, blue: 0.15)
    static let line = Color(red: 0.25, green: 0.25, blue: 0.28)
    static let text = Color(red: 0.97, green: 0.96, blue: 0.94)
    static let muted = Color(red: 0.72, green: 0.71, blue: 0.74)
    static let coral = Color(red: 1, green: 0.47, blue: 0.44)
    static let violet = Color(red: 0.75, green: 0.69, blue: 1)
    static let amber = Color(red: 1, green: 0.78, blue: 0.41)
    static let mint = Color(red: 0.55, green: 0.88, blue: 0.73)

    static func stage(_ value: ContentStage) -> Color {
        switch value {
        case .idea: violet
        case .draft: amber
        case .ready: coral
        case .published: mint
        }
    }

    static func format(_ value: ContentFormat) -> Color {
        switch value {
        case .post: coral
        case .reel: violet
        case .story: amber
        }
    }

    static func symbol(_ value: ContentFormat) -> String {
        switch value {
        case .post: "photo"
        case .reel: "play.rectangle"
        case .story: "rectangle.dashed"
        }
    }
}

struct MacContentView: View {
    let store: ContentStore
    @State private var selectedID: UUID?
    @Environment(SchedulePreferences.self) private var schedulePreferences
    @State private var editor: MacEditorRequest?
    @State private var deleteID: UUID?
    @State private var error: String?

    private var selected: ContentItem? {
        store.items.first { $0.id == selectedID }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 205, ideal: 230, max: 280)
        } content: {
            schedule
                .navigationSplitViewColumnWidth(min: 250, ideal: 325, max: 450)
                .navigationTitle("Schedule")
        } detail: {
            Group {
                if let item = selected {
                    detail(item)
                        .navigationTitle(item.title)
                } else {
                    emptyDetail
                        .navigationTitle("Editorial desk")
                }
            }
            .frame(minWidth: 330, maxWidth: .infinity, maxHeight: .infinity)
            .background(MacInk.base)
        }
        .navigationSplitViewStyle(.balanced)
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    editor = MacEditorRequest(itemID: nil)
                } label: {
                    Label("New content", systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: [.command])
                .accessibilityIdentifier("mac-add-content")
            }
        }
        .sheet(item: $editor) { request in
            MacContentEditor(item: request.itemID.flatMap { id in store.items.first { $0.id == id } }) { title, format, campaign, date, brief, caption in
                if let id = request.itemID {
                    guard let fresh = store.items.first(where: { $0.id == id }) else { throw ContentStoreError.missingItem }
                    try store.edit(fresh, title: title, format: format, campaign: campaign, scheduledAt: date, brief: brief, caption: caption)
                    revealEditedItem(id)
                } else {
                    let fresh = try store.create(title: title, format: format, campaign: campaign, scheduledAt: date, brief: brief, caption: caption)
                    schedulePreferences.reveal(fresh)
                    selectedID = fresh.id
                }
            }
            .preferredColorScheme(.dark)
        }
        .alert("Couldn't update content", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        .confirmationDialog("Delete this content permanently?", isPresented: Binding(
            get: { deleteID != nil }, set: { if !$0 { deleteID = nil } }
        ), titleVisibility: .visible, presenting: deleteID) { id in
            Button("Delete content", role: .destructive) {
                perform {
                    guard let fresh = store.items.first(where: { $0.id == id }) else { throw ContentStoreError.missingItem }
                    try store.delete(fresh)
                    selectedID = nil
                }
                deleteID = nil
            }
            Button("Cancel", role: .cancel) { deleteID = nil }
        } message: { _ in
            Text("The entry and its preparation history will be removed from this device.")
        }
        .onAppear {
            if selectedID == nil {
                let visible = store.items.filter { schedulePreferences.includes($0) }
                selectedID = visible.first(where: { $0.stage != .published })?.id ?? visible.first?.id
            }
        }
        .onChange(of: schedulePreferences.stage) {
            if let item = selected, !schedulePreferences.includes(item) { selectedID = nil }
        }
        .accessibilityIdentifier("mac-planner")
    }

    private var sidebar: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("CREATORFLOW", systemImage: "sparkle")
                        .font(.system(.caption, design: .monospaced, weight: .bold))
                        .foregroundStyle(MacInk.coral)
                        .tracking(1)
                    Text("The editorial\ndesk.")
                        .font(.system(size: 29, weight: .heavy, design: .serif))
                        .foregroundStyle(MacInk.text)
                        .accessibilityAddTraits(.isHeader)
                    Text(Date.now.formatted(.dateTime.month(.wide).year()))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(MacInk.violet)
                }

                weekOverview

                VStack(alignment: .leading, spacing: 5) {
                    macEyebrow("WORKFLOW")
                    filterButton(nil)
                    ForEach(ContentStage.allCases) { stage in
                        filterButton(stage)
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: "internaldrive")
                    Text("Stored on this Mac")
                }
                .font(.caption)
                .foregroundStyle(MacInk.muted)
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var weekOverview: some View {
        let days = (0..<7).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: .now))
        }
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("NEXT 7 DAYS")
                    .font(.system(.caption2, design: .monospaced, weight: .bold))
                    .tracking(1)
                Spacer()
                Image(systemName: "calendar").accessibilityHidden(true)
            }
            HStack(spacing: 2) {
                ForEach(days, id: \.self) { day in
                    let count = store.items.filter { Calendar.current.isDate($0.scheduledAt, inSameDayAs: day) }.count
                    VStack(spacing: 5) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                            .font(.caption2.weight(.medium))
                        Text(day.formatted(.dateTime.day()))
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                        Circle()
                            .fill(count > 0 ? MacInk.base : .black.opacity(0.15))
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(Calendar.current.isDateInToday(day) ? Color.white.opacity(0.45) : .clear,
                                in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(day.formatted(date: .complete, time: .omitted)), \(count) planned")
                }
            }
        }
        .padding(12)
        .foregroundStyle(MacInk.base)
        .background(MacInk.violet, in: RoundedRectangle(cornerRadius: 12))
    }

    private func filterButton(_ stage: ContentStage?) -> some View {
        let count = store.items.filter { stage == nil || $0.stage == stage }.count
        let isSelected = schedulePreferences.stage == stage
        return Button {
            schedulePreferences.stage = stage
        } label: {
            HStack(spacing: 9) {
                Circle()
                    .fill(stage.map(MacInk.stage) ?? MacInk.text)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text(stage?.rawValue ?? "All content")
                    .font(.subheadline.weight(isSelected ? .semibold : .regular))
                Spacer()
                Text(count.formatted())
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(MacInk.muted)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 9)
            .background(isSelected ? MacInk.panel : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(MacInk.text)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("mac-filter-\(stage?.rawValue.lowercased() ?? "all")")
    }

    private func revealEditedItem(_ id: UUID) {
        if let fresh = store.items.first(where: { $0.id == id }) {
            schedulePreferences.reveal(fresh)
        }
    }

    private var displayedGroups: [ScheduleGroup] {
        let today = Calendar.current.startOfDay(for: .now)
        return schedulePreferences.visibleGroups(store.groups())
            .sorted { left, right in
                let lp = left.day < today
                let rp = right.day < today
                if lp != rp { return !lp }
                return lp ? left.day > right.day : left.day < right.day
            }
    }

    private var schedule: some View {
        Group {
            if displayedGroups.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 34))
                        .foregroundStyle(MacInk.violet)
                    Text("Nothing scheduled")
                        .font(.headline)
                    Text("Try another workflow stage or add content.")
                        .font(.subheadline)
                        .foregroundStyle(MacInk.muted)
                        .multilineTextAlignment(.center)
                    if schedulePreferences.stage != nil {
                        Button("Show all stages") { schedulePreferences.stage = nil }
                    }
                    Button("New content") {
                        editor = MacEditorRequest(itemID: nil)
                    }
                    .controlSize(.large)
                    .buttonStyle(.borderedProminent)
                    .tint(MacInk.coral)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(selection: $selectedID) {
                    ForEach(displayedGroups) { group in
                        Section {
                            ForEach(group.items) { item in
                                scheduleRow(item)
                                    .tag(item.id)
                                    .accessibilityIdentifier("mac-open-content-\(item.title)")
                            }
                        } header: {
                            Text(dayLabel(group.day))
                                .font(.system(.caption, design: .monospaced, weight: .semibold))
                                .foregroundStyle(MacInk.violet)
                        }
                    }
                }
                .listStyle(.inset)
                .scrollContentBackground(.hidden)
            }
        }
        .background(MacInk.base)
    }

    private func dayLabel(_ day: Date) -> String {
        let date = day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        if Calendar.current.isDateInToday(day) { return "TODAY / \(date.uppercased())" }
        if Calendar.current.isDateInTomorrow(day) { return "TOMORROW / \(date.uppercased())" }
        return date.uppercased()
    }

    private func scheduleRow(_ item: ContentItem) -> some View {
        HStack(spacing: 11) {
            Image(systemName: MacInk.symbol(item.format))
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(MacInk.base)
                .frame(width: 40, height: 47)
                .background(MacInk.format(item.format), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(MacInk.text)
                Text("\(item.format.rawValue)  •  \(item.scheduledAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(MacInk.muted)
                HStack(spacing: 5) {
                    Circle().fill(MacInk.stage(item.stage)).frame(width: 6, height: 6)
                    Text(item.stage.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(MacInk.stage(item.stage))
                }
            }
            Spacer()
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var emptyDetail: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.system(size: 42))
                .foregroundStyle(MacInk.coral)
            Text("A space for your ideas.")
                .font(.system(.title, design: .serif, weight: .bold))
            Text("Select something from the schedule to see its brief and preparation.")
                .font(.subheadline)
                .foregroundStyle(MacInk.muted)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func detail(_ item: ContentItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                HStack {
                    MacStatusBadge(stage: item.stage)
                    Spacer()
                    ShareLink(item: shareText(item)) {
                        Label("Share brief", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("mac-share-brief")
                    if item.stage != .published {
                        Button {
                            editor = MacEditorRequest(itemID: item.id)
                        } label: {
                            Label("Edit", systemImage: "slider.horizontal.3")
                        }
                        .accessibilityIdentifier("mac-edit-content")
                    }
                }
                detailHeader(item)
                textCard("CAPTION", text: item.caption, placeholder: "No caption yet.")
                preparation(item)
                workflow(item)
                textCard("CREATIVE BRIEF", text: item.brief, placeholder: "No creative direction yet.")
                Button(role: .destructive) { deleteID = item.id } label: {
                    Label("Delete content", systemImage: "trash")
                }
                .accessibilityIdentifier("mac-delete-content")
            }
            .padding(22)
            .frame(maxWidth: 660)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("mac-content-detail")
    }

    private func detailHeader(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label(item.format.rawValue.uppercased(), systemImage: MacInk.symbol(item.format))
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .tracking(1)
            Text(item.title)
                .font(.system(size: 33, weight: .heavy, design: .serif))
                .accessibilityAddTraits(.isHeader)
            Text(item.scheduledAt.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline.weight(.medium))
            if !item.campaign.isEmpty {
                Label(item.campaign, systemImage: "tag")
                    .font(.subheadline.weight(.medium))
            }
        }
        .foregroundStyle(MacInk.base)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(MacInk.format(item.format), in: RoundedRectangle(cornerRadius: 12))
    }

    private func textCard(_ title: String, text: String, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            macEyebrow(title)
            Text(text.isEmpty ? placeholder : text)
                .font(.body)
                .foregroundStyle(text.isEmpty ? MacInk.muted : MacInk.text)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .macPanel()
    }

    private func preparation(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Preparation")
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(item.completedSteps.count)/\(PrepStep.allCases.count)")
                    .font(.system(.headline, design: .monospaced, weight: .bold))
                    .foregroundStyle(MacInk.amber)
            }
            HStack(spacing: 4) {
                ForEach(PrepStep.allCases) { step in
                    Capsule()
                        .fill(item.completedSteps.contains(step) ? MacInk.amber : MacInk.line)
                        .frame(height: 4)
                }
            }
            .accessibilityHidden(true)
            ForEach(Array(PrepStep.allCases.enumerated()), id: \.element) { index, step in
                Toggle(step.rawValue, isOn: Binding(
                    get: { item.completedSteps.contains(step) },
                    set: { desired in
                        perform {
                            guard let fresh = store.items.first(where: { $0.id == item.id }) else { throw ContentStoreError.missingItem }
                            if desired != fresh.completedSteps.contains(step) {
                                try store.toggle(step, in: fresh)
                                revealEditedItem(item.id)
                            }
                        }
                    }
                ))
                .toggleStyle(.checkbox)
                .tint(MacInk.amber)
                .disabled(item.stage == .published)
                .accessibilityIdentifier("mac-checklist-\(index)")
            }
        }
        .macPanel()
    }

    private func workflow(_ item: ContentItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            macEyebrow("WORKFLOW")
            HStack(spacing: 5) {
                ForEach(ContentStage.allCases) { stage in
                    Text(stage.rawValue)
                        .font(.caption.weight(.semibold))
                        .padding(.vertical, 7)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(stage == item.stage ? MacInk.base : MacInk.muted)
                        .background(stage == item.stage ? MacInk.stage(stage) : MacInk.base,
                                    in: RoundedRectangle(cornerRadius: 5))
                        .accessibilityAddTraits(stage == item.stage ? .isSelected : [])
                }
            }
            if item.stage == .published {
                Label("Published • read-only record", systemImage: "checkmark.seal")
                    .font(.caption)
                    .foregroundStyle(MacInk.mint)
            } else {
                if item.stage == .draft && !item.canMarkReady {
                    Text("Finish the preparation checklist and caption before marking ready.")
                        .font(.caption)
                        .foregroundStyle(MacInk.muted)
                }
                HStack {
                    ForEach(nextStages(item.stage)) { stage in
                        Button {
                            perform {
                                guard let fresh = store.items.first(where: { $0.id == item.id }) else { throw ContentStoreError.missingItem }
                                try store.transition(fresh, to: stage)
                                revealEditedItem(item.id)
                            }
                        } label: {
                            Text(actionName(stage))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(MacInk.stage(stage))
                        .disabled(stage == .ready && !item.canMarkReady)
                        .accessibilityIdentifier("mac-status-\(stage.rawValue.lowercased())")
                    }
                }
            }
        }
        .macPanel()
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

    private func perform(_ action: () throws -> Void) {
        do { try action() }
        catch { self.error = error.localizedDescription }
    }
}

private struct MacStatusBadge: View {
    let stage: ContentStage
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(MacInk.stage(stage)).frame(width: 7, height: 7)
                .accessibilityHidden(true)
            Text(stage.rawValue.uppercased())
                .font(.system(.caption, design: .monospaced, weight: .bold))
                .foregroundStyle(MacInk.stage(stage))
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(MacInk.panel, in: Capsule())
    }
}

private struct MacEditorRequest: Identifiable {
    let id = UUID()
    let itemID: UUID?
}

private struct MacContentEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var format: ContentFormat
    @State private var campaign: String
    @State private var date: Date
    @State private var brief: String
    @State private var caption: String
    @State private var error: String?
    let editing: Bool
    let save: (String, ContentFormat, String, Date, String, String) throws -> Void

    init(item: ContentItem?, save: @escaping (String, ContentFormat, String, Date, String, String) throws -> Void) {
        editing = item != nil
        _title = State(initialValue: item?.title ?? "")
        _format = State(initialValue: item?.format ?? .post)
        _campaign = State(initialValue: item?.campaign ?? "")
        _date = State(initialValue: item?.scheduledAt ?? .now)
        _brief = State(initialValue: item?.brief ?? "")
        _caption = State(initialValue: item?.caption ?? "")
        self.save = save
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            Text(editing ? "Refine the idea." : "Make something.")
                .font(.system(.largeTitle, design: .serif, weight: .heavy))
                .foregroundStyle(MacInk.text)
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 6) {
                        macEyebrow("TITLE")
                        TextField("Content title", text: $title)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("mac-content-title")
                    }
                    HStack(alignment: .top, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            macEyebrow("FORMAT")
                            Picker("Format", selection: $format) {
                                ForEach(ContentFormat.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .accessibilityLabel("Format")
                            .accessibilityIdentifier("mac-content-format")
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            macEyebrow("CAMPAIGN")
                            TextField("Campaign or series", text: $campaign)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("mac-content-campaign")
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        macEyebrow("SCHEDULE")
                        DatePicker("Date and time", selection: $date)
                            .accessibilityIdentifier("mac-content-date")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        macEyebrow("CREATIVE BRIEF")
                        TextEditor(text: $brief)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 95)
                            .padding(7)
                            .background(MacInk.base, in: RoundedRectangle(cornerRadius: 7))
                            .accessibilityLabel("Creative brief")
                            .accessibilityIdentifier("mac-content-brief")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        macEyebrow("CAPTION")
                        TextEditor(text: $caption)
                            .font(.body)
                            .scrollContentBackground(.hidden)
                            .frame(minHeight: 130)
                            .padding(7)
                            .background(MacInk.base, in: RoundedRectangle(cornerRadius: 7))
                            .accessibilityLabel("Caption")
                            .accessibilityIdentifier("mac-content-caption")
                    }
                }
                .padding(.trailing, 4)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("mac-cancel-editor")
                Button("Save content", action: commit)
                    .buttonStyle(.borderedProminent)
                    .tint(MacInk.coral)
                    .keyboardShortcut(.defaultAction)
                    .accessibilityIdentifier("mac-save-content")
            }
        }
        .padding(24)
        .frame(width: 620, height: 615)
        .background(MacInk.panel)
        .alert("Check your content", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }

    private func commit() {
        do {
            try save(title, format, campaign, date, brief, caption)
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

private func macEyebrow(_ value: String) -> some View {
    Text(value)
        .font(.system(.caption2, design: .monospaced, weight: .bold))
        .tracking(1)
        .foregroundStyle(MacInk.muted)
}

private extension View {
    func macPanel() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(MacInk.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(MacInk.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}
#endif
