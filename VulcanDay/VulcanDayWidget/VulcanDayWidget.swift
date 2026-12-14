
import WidgetKit
import SwiftUI

// MARK: - Widget Data

struct VDWEntry: TimelineEntry {
    let date: Date
    let lessons: [Lesson]
    let hasData: Bool
    let updatedAt: Date?
}

// MARK: - Timeline Provider

struct VDWProvider: TimelineProvider {

    func placeholder(in context: Context) -> VDWEntry {
        VDWEntry(
            date: Date(),
            lessons: SharedLessons.demoLessons,
            hasData: true,
            updatedAt: nil
        )
    }

    func getSnapshot(
        in context: Context,
        completion: @escaping (VDWEntry) -> Void
    ) {
        // Demo tylko w galerii widżetów; na ekranie głównym zawsze prawdziwe dane.
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }

        let stored = SharedLessons.loadStored()
        completion(
            VDWEntry(
                date: Date(),
                lessons: stored ?? [],
                hasData: stored != nil,
                updatedAt: SharedLessons.lastUpdated
            )
        )
    }

    func getTimeline(
        in context: Context,
        completion: @escaping (Timeline<VDWEntry>) -> Void
    ) {
        let calendar = Calendar.current
        let now = Date()

        let stored = SharedLessons.loadStored()
        let updatedAt = SharedLessons.lastUpdated

        let startOfMinute = calendar.dateInterval(of: .minute, for: now)?.start ?? now
        let minutesAhead = 180

        // Jeden wpis na minutę: odliczanie i zmiana „aktualna / następna lekcja”
        // aktualizują się bez ponownego pobierania danych.
        var entries: [VDWEntry] = []

        for step in 0..<minutesAhead {
            guard let date = calendar.date(
                byAdding: .minute,
                value: step,
                to: startOfMinute
            ) else { continue }

            entries.append(
                VDWEntry(
                    date: step == 0 ? now : date,
                    lessons: stored ?? [],
                    hasData: stored != nil,
                    updatedAt: updatedAt
                )
            )
        }

        let end = calendar.date(
            byAdding: .minute,
            value: minutesAhead,
            to: startOfMinute
        ) ?? now.addingTimeInterval(TimeInterval(minutesAhead * 60))

        completion(Timeline(entries: entries, policy: .after(end)))
    }
}

// MARK: - Widget View

struct VDWWidgetView: View {

    let entry: VDWEntry

    @Environment(\.widgetFamily) private var family

    private func startText(_ lesson: Lesson) -> String {
        lesson.time.components(separatedBy: " – ").first ?? ""
    }

    private var todayLessons: [Lesson] {
        entry.lessons
            .filter { $0.day == LessonTiming.todayName(for: entry.date) }
            .sorted { startText($0) < startText($1) }
    }

    /// Dzisiejsze lekcje, które jeszcze się nie skończyły.
    private var remainingToday: [Lesson] {
        todayLessons.filter { lesson in
            guard let range = LessonTiming.timeRange(of: lesson, basedOn: entry.date) else {
                return true
            }
            return range.end > entry.date
        }
    }

    private var lessonStatus: (
        lesson: Lesson,
        isOngoing: Bool,
        minutes: Int,
        progress: Double
    )? {
        LessonTiming.currentOrNextLesson(
            from: entry.lessons,
            now: entry.date
        )
    }

    private var upcoming: (dayLabel: String, lesson: Lesson)? {
        LessonTiming.upcomingDayLesson(
            from: entry.lessons,
            now: entry.date
        )
    }

    var body: some View {
        Group {
            if !entry.hasData {
                emptyWidget
            } else {
                switch family {
                case .systemSmall:
                    smallWidget
                case .systemMedium:
                    mediumWidget
                case .systemLarge:
                    largeWidget
                default:
                    smallWidget
                }
            }
        }
        .containerBackground(.background, for: .widget)
    }

    // MARK: Brak danych

    private var emptyWidget: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("VULCANDAY", systemImage: "calendar")
                .font(.caption2.bold())
                .foregroundStyle(.indigo)

            Spacer(minLength: 2)

            Text("Brak danych")
                .font(.headline)

            Text("Otwórz VulcanDay i połącz konto eduVULCAN.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(12)
    }

    // MARK: Small Widget

    private func compactBlock(
        lesson: Lesson,
        caption: String,
        timeSize: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {

            Text(startText(lesson))
                .font(.system(size: timeSize, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Text(lesson.name)
                .font(.headline)
                .lineLimit(2)
                .minimumScaleFactor(0.7)

            Label(
                "Sala \(lesson.room)",
                systemImage: "door.left.hand.open"
            )
            .font(.caption2)
            .foregroundStyle(.secondary)

            Text(caption)
                .font(.caption2.bold())
                .foregroundStyle(.indigo)
        }
    }

    private var smallWidget: some View {
        VStack(alignment: .leading, spacing: 7) {

            Label("VULCANDAY", systemImage: "calendar")
                .font(.caption2.bold())
                .foregroundStyle(.indigo)

            Spacer(minLength: 2)

            if let status = lessonStatus {

                compactBlock(
                    lesson: status.lesson,
                    caption: status.isOngoing ? "TRWA" : "ZA \(status.minutes) MIN",
                    timeSize: 27
                )

            } else if let upcoming {

                compactBlock(
                    lesson: upcoming.lesson,
                    caption: upcoming.dayLabel.uppercased(),
                    timeSize: 27
                )

            } else {
                Text("Brak kolejnych lekcji")
                    .font(.headline)

                Text("Miłego dnia!")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(12)
    }

    // MARK: Medium Widget

    private var mediumHeader: String {
        if let status = lessonStatus {
            return status.isOngoing ? "TERAZ" : "NASTĘPNA LEKCJA"
        }
        if let upcoming {
            return "\(upcoming.dayLabel.uppercased()) · PIERWSZA LEKCJA"
        }
        return "BRAK LEKCJI"
    }

    private var mediumWidget: some View {
        HStack(alignment: .top, spacing: 18) {

            VStack(alignment: .leading, spacing: 8) {

                Text(mediumHeader)
                    .font(.caption2.bold())
                    .foregroundStyle(.indigo)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                if let status = lessonStatus {

                    mediumLesson(
                        lesson: status.lesson,
                        caption: status.isOngoing
                            ? "Koniec za \(status.minutes) min"
                            : "Za \(status.minutes) min"
                    )

                } else if let upcoming {

                    mediumLesson(lesson: upcoming.lesson, caption: nil)

                } else {
                    Text("Brak lekcji")
                        .font(.headline)
                }
            }

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 9) {

                Text("DZISIAJ")
                    .font(.caption2.bold())
                    .foregroundStyle(.secondary)

                if remainingToday.isEmpty {
                    Text(todayLessons.isEmpty ? "Brak zajęć" : "Koniec zajęć na dziś")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(remainingToday.prefix(4)) { lesson in
                        lessonItem(lesson)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding()
    }

    private func mediumLesson(lesson: Lesson, caption: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {

            Text(startText(lesson))
                .font(.system(size: 32, weight: .bold, design: .rounded))

            Text(lesson.name)
                .font(.headline)
                .lineLimit(2)

            Label(
                "Sala \(lesson.room)",
                systemImage: "door.left.hand.open"
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if let caption {
                Text(caption)
                    .font(.caption.bold())
                    .foregroundStyle(.indigo)
            }
        }
    }

    // MARK: Large Widget

    private let largeLimit = 8

    private var largeWidget: some View {
        VStack(alignment: .leading, spacing: 11) {

            HStack {
                Text("VULCANDAY")
                    .font(.caption.bold())
                    .foregroundStyle(.indigo)

                Spacer()

                if let updated = entry.updatedAt {
                    Text("Zaktualizowano \(updated, format: .dateTime.hour().minute())")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Text("Twój plan dnia")
                .font(.title2.bold())

            if let status = lessonStatus {
                HStack {
                    Text(status.isOngoing ? "Aktualnie trwa:" : "Następna lekcja:")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text(status.isOngoing ? "TRWA" : "ZA \(status.minutes) MIN")
                        .font(.caption2.bold())
                        .foregroundStyle(.indigo)
                }

                Text(status.lesson.name)
                    .font(.headline)

            } else if let upcoming {
                Text("\(upcoming.dayLabel): \(startText(upcoming.lesson)) · \(upcoming.lesson.name)")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(2)
            }

            Divider()

            if remainingToday.isEmpty {
                Text(todayLessons.isEmpty ? "Brak lekcji na dziś." : "Koniec zajęć na dziś.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(remainingToday.prefix(largeLimit)) { lesson in
                    lessonItem(lesson)
                }

                if remainingToday.count > largeLimit {
                    Text("+ \(remainingToday.count - largeLimit) więcej")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding()
    }

    // MARK: Lesson Row

    private func lessonItem(_ lesson: Lesson) -> some View {

        let isCurrent = lessonStatus?.isOngoing == true &&
                        lessonStatus?.lesson.id == lesson.id

        return HStack(spacing: 10) {

            Text(startText(lesson))
                .font(.system(.caption, design: .rounded))
                .fontWeight(.semibold)
                .foregroundStyle(isCurrent ? .white : .indigo)
                .frame(width: 48, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(lesson.name)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(isCurrent ? .white : .primary)

                Text("Sala \(lesson.room)")
                    .font(.caption2)
                    .foregroundStyle(isCurrent ? .white.opacity(0.8) : .secondary)
            }

            Spacer(minLength: 0)

            if isCurrent {
                Text("TERAZ")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(.indigo, in: Capsule())
            }
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 5)
        .background {
            if isCurrent {
                RoundedRectangle(cornerRadius: 9)
                    .fill(.indigo)
            }
        }
    }
}

// MARK: - Widget Configuration

struct VulcanDayWidget: Widget {

    let kind = "VulcanDayWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(
            kind: kind,
            provider: VDWProvider()
        ) { entry in
            VDWWidgetView(entry: entry)
        }
        .configurationDisplayName("VulcanDay")
        .description("Twój plan lekcji zawsze pod ręką.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge
        ])
    }
}
