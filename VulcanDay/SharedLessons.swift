import Foundation
import WidgetKit

struct Lesson: Identifiable, Codable {
    var id: UUID
    var day: String
    var time: String
    var name: String
    var room: String
    var teacher: String

    init(
        id: UUID = UUID(),
        day: String,
        time: String,
        name: String,
        room: String,
        teacher: String
    ) {
        self.id = id
        self.day = day
        self.time = time
        self.name = name
        self.room = room
        self.teacher = teacher
    }
}

struct SharedLessons {
    static let groupID = "group.com.artem.VulcanDay"
    static let storageKey = "sharedLessons"
    static let updatedKey = "sharedLessonsUpdatedAt"

    static let demoLessons: [Lesson] = [
        Lesson(day: "Poniedziałek", time: "08:00 – 08:45", name: "Matematyka", room: "12", teacher: "Jan Kowalski"),
        Lesson(day: "Poniedziałek", time: "08:55 – 09:40", name: "Język polski", room: "8", teacher: "Anna Nowak"),
        Lesson(day: "Poniedziałek", time: "09:50 – 10:35", name: "Język angielski", room: "15", teacher: "Piotr Wiśniewski"),
        Lesson(day: "Wtorek", time: "08:00 – 08:45", name: "Informatyka", room: "21", teacher: "Marek Zieliński"),
        Lesson(day: "Wtorek", time: "08:55 – 09:40", name: "Matematyka", room: "12", teacher: "Jan Kowalski"),
        Lesson(day: "Środa", time: "09:50 – 10:35", name: "Historia", room: "10", teacher: "Adam Nowak")
    ]

    static func load() -> [Lesson] {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = defaults.data(forKey: storageKey),
              let lessons = try? JSONDecoder().decode([Lesson].self, from: data)
        else {
            return demoLessons
        }

        return lessons
    }

    static func loadStored() -> [Lesson]? {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = defaults.data(forKey: storageKey)
        else {
            return nil
        }

        return try? JSONDecoder().decode([Lesson].self, from: data)
    }

    static var lastUpdated: Date? {
        guard let defaults = UserDefaults(suiteName: groupID) else { return nil }
        let value = defaults.double(forKey: updatedKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    static func save(_ lessons: [Lesson]) {
        guard let defaults = UserDefaults(suiteName: groupID),
              let data = try? JSONEncoder().encode(lessons)
        else {
            return
        }

        defaults.set(data, forKey: storageKey)
        defaults.set(Date().timeIntervalSince1970, forKey: updatedKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}


struct LessonTiming {

    static func todayName(for date: Date = Date()) -> String {
        let weekday = Calendar.current.component(.weekday, from: date)

        switch weekday {
        case 2: return "Poniedziałek"
        case 3: return "Wtorek"
        case 4: return "Środa"
        case 5: return "Czwartek"
        case 6: return "Piątek"
        case 7: return "Sobota"
        default: return "Niedziela"
        }
    }

    static func currentOrNextLesson(
        from lessons: [Lesson],
        now: Date = Date()
    ) -> (lesson: Lesson, isOngoing: Bool, minutes: Int, progress: Double)? {

        let today = todayName(for: now)

        let todayLessons = lessons
            .filter { $0.day == today }
            .compactMap { lesson -> (Lesson, Date, Date)? in
                let times = lesson.time.components(separatedBy: "–")

                guard times.count == 2,
                      let start = makeDate(times[0], basedOn: now),
                      let end = makeDate(times[1], basedOn: now)
                else {
                    return nil
                }

                return (lesson, start, end)
            }
            .sorted { $0.1 < $1.1 }

        if let current = todayLessons.first(where: {
            $0.1 <= now && now < $0.2
        }) {
            let remaining = Int(
                ceil(current.2.timeIntervalSince(now) / 60)
            )

            let duration = current.2.timeIntervalSince(current.1)
            let elapsed = now.timeIntervalSince(current.1)
            let progress = min(max(elapsed / duration, 0), 1)

            return (current.0, true, remaining, progress)
        }

        if let next = todayLessons.first(where: {
            $0.1 > now
        }) {
            let remaining = Int(
                ceil(next.1.timeIntervalSince(now) / 60)
            )

            return (next.0, false, remaining, 0)
        }

        return nil
    }

    static func timeRange(
        of lesson: Lesson,
        basedOn date: Date
    ) -> (start: Date, end: Date)? {

        let times = lesson.time.components(separatedBy: "–")

        guard times.count == 2,
              let start = makeDate(times[0], basedOn: date),
              let end = makeDate(times[1], basedOn: date)
        else {
            return nil
        }

        return (start, end)
    }

    static func upcomingDayLesson(
        from lessons: [Lesson],
        now: Date = Date()
    ) -> (dayLabel: String, lesson: Lesson)? {

        let names = [
            "Poniedziałek", "Wtorek", "Środa", "Czwartek",
            "Piątek", "Sobota", "Niedziela"
        ]

        guard let todayIndex = names.firstIndex(of: todayName(for: now)) else {
            return nil
        }

        for offset in 1...7 {
            let name = names[(todayIndex + offset) % 7]

            let first = lessons
                .filter { $0.day == name }
                .sorted {
                    ($0.time.components(separatedBy: " – ").first ?? "")
                    <
                    ($1.time.components(separatedBy: " – ").first ?? "")
                }
                .first

            if let first {
                return (offset == 1 ? "Jutro" : name, first)
            }
        }

        return nil
    }

    private static func makeDate(
        _ time: String,
        basedOn date: Date
    ) -> Date? {

        let parts = time.trimmingCharacters(in: .whitespaces)
            .split(separator: ":")

        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]),
              (0...23).contains(hour),
              (0...59).contains(minute)
        else {
            return nil
        }

        return Calendar.current.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: date
        )
    }
}

