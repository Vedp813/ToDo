import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Shared App Group Store

private let kAppGroupId = "group.com.app.todo.discipline"
private let kHabitsKey = "discipline_habits_json"
private let kPendingCheckinsKey = "discipline_pending_checkins"

struct WidgetHabitModel: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let color: String
    let icon: String
    var streak: Int
    let is_quit: Bool
    var done_today: Bool
    var slipped_today: Bool
    var today_label: String
    let weeks: Int
    var days: [Double]

    var lastSevenDays: [Double] {
        let nonFuture = days.filter { $0 > -1.5 }
        if nonFuture.count >= 7 {
            return Array(nonFuture.suffix(7))
        }
        return Array(repeating: 0.0, count: 7 - nonFuture.count) + nonFuture
    }
}

enum DisciplineWidgetStore {
    static func loadHabits() -> [WidgetHabitModel] {
        guard let defaults = UserDefaults(suiteName: kAppGroupId),
              let raw = defaults.string(forKey: kHabitsKey),
              let data = raw.data(using: .utf8)
        else { return [] }
        return (try? JSONDecoder().decode([WidgetHabitModel].self, from: data)) ?? []
    }

    static func saveHabits(_ habits: [WidgetHabitModel]) {
        guard let defaults = UserDefaults(suiteName: kAppGroupId),
              let data = try? JSONEncoder().encode(habits),
              let raw = String(data: data, encoding: .utf8)
        else { return }
        defaults.set(raw, forKey: kHabitsKey)
    }

    static func toggleTodayCheckIn(habitId: String) {
        var habits = loadHabits()
        guard let idx = habits.firstIndex(where: { $0.id == habitId }) else { return }

        var h = habits[idx]
        let newDone = !h.done_today
        h.done_today = newDone
        if h.is_quit {
            h.slipped_today = !newDone
            h.streak = newDone ? max(1, h.streak + 1) : 0
            h.today_label = newDone ? "\(h.streak)d clean" : "Slip logged"
        } else {
            h.streak = max(0, h.streak + (newDone ? 1 : -1))
            h.today_label = newDone ? "Done today" : "Tap to complete"
        }

        if let todayIdx = h.days.lastIndex(where: { $0 > -1.5 }) {
            h.days[todayIdx] = newDone ? 1.0 : (h.is_quit ? -1.0 : 0.0)
        }
        habits[idx] = h
        saveHabits(habits)

        guard let defaults = UserDefaults(suiteName: kAppGroupId) else { return }
        var pending: [[String: String]] = []
        if let raw = defaults.string(forKey: kPendingCheckinsKey),
           let data = raw.data(using: .utf8),
           let decoded = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] {
            pending = decoded
        }

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd"
        pending.append(["habitId": habitId, "date": fmt.string(from: Date())])

        if let outData = try? JSONSerialization.data(withJSONObject: pending),
           let outStr = String(data: outData, encoding: .utf8) {
            defaults.set(outStr, forKey: kPendingCheckinsKey)
        }
    }
}

// MARK: - AppEntity & Interactive Intents

@available(iOS 17.0, *)
struct HabitEntity: AppEntity {
    var id: String
    var name: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Habit"
    static var defaultQuery = HabitEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

@available(iOS 17.0, *)
struct HabitEntityQuery: EntityQuery {
    func entities(for identifiers: [HabitEntity.ID]) async throws -> [HabitEntity] {
        DisciplineWidgetStore.loadHabits()
            .filter { identifiers.contains($0.id) }
            .map { HabitEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [HabitEntity] {
        DisciplineWidgetStore.loadHabits()
            .map { HabitEntity(id: $0.id, name: $0.name) }
    }

    func defaultResult() async -> HabitEntity? {
        guard let first = DisciplineWidgetStore.loadHabits().first else { return nil }
        return HabitEntity(id: first.id, name: first.name)
    }
}

@available(iOS 17.0, *)
struct SelectHabitIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Select Habit"
    static var description = IntentDescription("Choose which habit to display on this widget.")

    @Parameter(title: "Habit")
    var habit: HabitEntity?
}

@available(iOS 17.0, *)
struct CheckInHabitIntent: AppIntent {
    static var title: LocalizedStringResource = "Check In Habit"

    @Parameter(title: "Habit ID")
    var habitId: String

    init() {}
    init(habitId: String) {
        self.habitId = habitId
    }

    func perform() async throws -> some IntentResult {
        DisciplineWidgetStore.toggleTodayCheckIn(habitId: habitId)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

// MARK: - 1. Single-Habit Grid Widget (Small & Medium)

@available(iOS 17.0, *)
struct DisciplineEntry: TimelineEntry {
    let date: Date
    let habit: WidgetHabitModel?
}

@available(iOS 17.0, *)
struct DisciplineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DisciplineEntry {
        DisciplineEntry(date: Date(), habit: Self.sampleHabit)
    }

    func snapshot(for configuration: SelectHabitIntent, in context: Context) async -> DisciplineEntry {
        let all = DisciplineWidgetStore.loadHabits()
        let selected = all.first { $0.id == configuration.habit?.id } ?? all.first ?? Self.sampleHabit
        return DisciplineEntry(date: Date(), habit: selected)
    }

    func timeline(for configuration: SelectHabitIntent, in context: Context) async -> Timeline<DisciplineEntry> {
        let all = DisciplineWidgetStore.loadHabits()
        let selected = all.first { $0.id == configuration.habit?.id } ?? all.first
        let entry = DisciplineEntry(date: Date(), habit: selected)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        return Timeline(entries: [entry], policy: .after(nextRefresh))
    }

    static var sampleHabit: WidgetHabitModel {
        let days = (0..<112).map { i in (i % 4 == 0) ? 0.0 : 1.0 }
        return WidgetHabitModel(
            id: "sample",
            name: "Move Your Body",
            description: "Daily workout",
            color: "#8B5CF6",
            icon: "fitness",
            streak: 14,
            is_quit: false,
            done_today: true,
            slipped_today: false,
            today_label: "Done today",
            weeks: 16,
            days: days
        )
    }
}

@available(iOS 17.0, *)
struct DisciplineHabitWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: DisciplineEntry

    var body: some View {
        if let habit = entry.habit {
            let accent = Color(hex: habit.color)
            let cols = (family == .systemMedium) ? 16 : 8

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(habit.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(hex: "#F8FAFC"))
                            .lineLimit(1)

                        HStack(spacing: 4) {
                            if habit.streak > 0 {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(accent)
                                Text(habit.is_quit ? "\(habit.streak)d clean" : "\(habit.streak)d")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(accent)
                            }
                            if family == .systemMedium && !habit.today_label.isEmpty {
                                Text("· \(habit.today_label)")
                                    .font(.system(size: 11))
                                    .foregroundColor(Color(hex: "#94A3B8"))
                                    .lineLimit(1)
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    Button(intent: CheckInHabitIntent(habitId: habit.id)) {
                        let isSlippedQuit = habit.is_quit && !habit.done_today
                        let btnColor = isSlippedQuit ? Color(hex: "#EF4444") : accent
                        Image(systemName: habit.done_today ? "checkmark" : (isSlippedQuit ? "exclamationmark" : "checkmark"))
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(habit.done_today ? .white : btnColor)
                            .frame(width: 29, height: 29)
                            .background(
                                RoundedRectangle(cornerRadius: 9.5)
                                    .fill(habit.done_today ? accent : btnColor.opacity(0.18))
                            )
                    }
                    .buttonStyle(.plain)
                }

                Spacer(minLength: 0)

                HabitMiniGridView(
                    days: habit.days,
                    totalWeeks: habit.weeks,
                    visibleWeeks: cols,
                    accent: accent
                )
            }
            .padding(2)
            .containerBackground(Color(hex: "#141720"), for: .widget)
        } else {
            VStack(spacing: 6) {
                Text("To-Done")
                    .font(.system(size: 16, weight: .black))
                    .foregroundColor(Color(hex: "#F8FAFC"))
                Text("Open app to add a habit")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#94A3B8"))
            }
            .containerBackground(Color(hex: "#141720"), for: .widget)
        }
    }
}

struct HabitMiniGridView: View {
    let days: [Double]
    let totalWeeks: Int
    let visibleWeeks: Int
    let accent: Color

    var body: some View {
        let cols = min(visibleWeeks, totalWeeks)
        let startCol = max(0, totalWeeks - cols)
        let spacing: CGFloat = 3.0

        HStack(spacing: spacing) {
            ForEach(0..<cols, id: \.self) { c in
                VStack(spacing: spacing) {
                    ForEach(0..<7, id: \.self) { r in
                        let idx = (startCol + c) * 7 + r
                        let val = idx < days.count ? days[idx] : 0.0
                        RoundedRectangle(cornerRadius: 2.8)
                            .fill(tileColor(val))
                            .aspectRatio(1, contentMode: .fit)
                    }
                }
            }
        }
    }

    private func tileColor(_ value: Double) -> Color {
        if value <= -1.5 {
            return Color(hex: "#1E2230").opacity(0.35)
        } else if value < 0 {
            return Color(hex: "#EF4444").opacity(0.38)
        } else if value >= 1.0 {
            return accent
        } else if value > 0 {
            return accent.opacity(0.32 + value * 0.56)
        } else {
            // HabitKit signature: tinted empty tiles
            return accent.opacity(0.15)
        }
    }
}

@available(iOS 17.0, *)
struct DisciplineHabitWidget: Widget {
    let kind: String = "DisciplineHabitWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: kind,
            intent: SelectHabitIntent.self,
            provider: DisciplineProvider()
        ) { entry in
            DisciplineHabitWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Grid (Single)")
        .description("Pin any habit's streak and tile grid to your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 2. Multi-Habit List Widget (Medium & Large)

@available(iOS 17.0, *)
struct MultiHabitEntry: TimelineEntry {
    let date: Date
    let habits: [WidgetHabitModel]
}

@available(iOS 17.0, *)
struct MultiHabitProvider: TimelineProvider {
    func placeholder(in context: Context) -> MultiHabitEntry {
        MultiHabitEntry(date: Date(), habits: [DisciplineProvider.sampleHabit])
    }

    func getSnapshot(in context: Context, completion: @escaping (MultiHabitEntry) -> Void) {
        let loaded = DisciplineWidgetStore.loadHabits()
        completion(MultiHabitEntry(date: Date(), habits: loaded.isEmpty ? [DisciplineProvider.sampleHabit] : loaded))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MultiHabitEntry>) -> Void) {
        let loaded = DisciplineWidgetStore.loadHabits()
        let entry = MultiHabitEntry(date: Date(), habits: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

@available(iOS 17.0, *)
struct MultiHabitListWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: MultiHabitEntry

    var body: some View {
        let maxCount = (family == .systemLarge) ? 6 : 3
        let visible = Array(entry.habits.prefix(maxCount))
        let doneTotal = entry.habits.filter { $0.done_today }.count

        if visible.isEmpty {
            VStack(spacing: 6) {
                Text("Today's Habits")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color(hex: "#F8FAFC"))
                Text("Open To-Done to add habits")
                    .font(.system(size: 11.5))
                    .foregroundColor(Color(hex: "#94A3B8"))
            }
            .containerBackground(Color(hex: "#141720"), for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Today's Habits")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Color(hex: "#F8FAFC"))
                    Spacer()
                    Text("\(doneTotal)/\(entry.habits.count) done")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundColor(doneTotal == entry.habits.count ? Color(hex: "#10B981") : Color(hex: "#8B5CF6"))
                }

                ForEach(visible) { h in
                    let accent = Color(hex: h.color)
                    let last7 = h.lastSevenDays
                    HStack(spacing: 8) {
                        Circle()
                            .fill(accent)
                            .frame(width: 7, height: 7)

                        Text(h.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: "#F8FAFC"))
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        HStack(spacing: 3) {
                            ForEach(0..<7, id: \.self) { idx in
                                let v = last7[idx]
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(v >= 1.0 ? accent : (v > 0 ? accent.opacity(0.45) : accent.opacity(0.15)))
                                    .frame(width: 11, height: 11)
                            }
                        }

                        Button(intent: CheckInHabitIntent(habitId: h.id)) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(h.done_today ? .white : accent)
                                .frame(width: 24, height: 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 7.5)
                                        .fill(h.done_today ? accent : accent.opacity(0.18))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(2)
            .containerBackground(Color(hex: "#141720"), for: .widget)
        }
    }
}

@available(iOS 17.0, *)
struct MultiHabitListWidget: Widget {
    let kind: String = "MultiHabitListWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MultiHabitProvider()) { entry in
            MultiHabitListWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit List (Multi-Habit)")
        .description("View and check off multiple habits with 7-day mini grids right on your Home Screen.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
