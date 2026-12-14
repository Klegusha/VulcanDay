import Foundation

// MARK: - Kontekst (sesja + tożsamość + daty)

enum EduVulcanLiveContext {

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    static func loadSession() throws -> EduVulcanStoredSession? {
        guard let data = try EduVulcanSessionStore.load(), !data.isEmpty else {
            return nil
        }
        return try? decoder.decode(EduVulcanStoredSession.self, from: data)
    }

    static func requireContext() throws -> (pupil: EduVulcanPupil, identity: EduVulcanIdentity) {
        guard let session = try loadSession(),
              let pupil = session.pupils.first
        else {
            throw EduVulcanHebeError.notRegistered
        }

        let identity = try EduVulcanIdentity.load()

        guard identity.thumbprint == session.thumbprint else {
            throw EduVulcanHebeError.notRegistered
        }

        return (pupil, identity)
    }

    // MARK: Daty (strefa Europe/Warsaw)

    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = EduVulcanHebe.warsaw
        c.firstWeekday = 2
        return c
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = EduVulcanHebe.warsaw
        f.dateFormat = format
        return f
    }

    static func dayString(_ date: Date) -> String {
        formatter("yyyy-MM-dd").string(from: date)
    }

    static func parseDay(_ string: String) -> Date? {
        formatter("yyyy-MM-dd").date(from: String(string.prefix(10)))
    }

    static func combine(day: Date, time: String) -> Date? {
        let parts = time.split(separator: ":")
        guard parts.count >= 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1])
        else { return nil }

        return calendar.date(
            bySettingHour: hour,
            minute: minute,
            second: 0,
            of: day
        )
    }

    static func weekRange(now: Date = Date()) -> (from: Date, to: Date) {
        let cal = calendar
        var start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now

        let weekday = cal.component(.weekday, from: now)
        if weekday == 1 || weekday == 7 {
            start = cal.date(byAdding: .day, value: 7, to: start) ?? start
        }

        let end = cal.date(byAdding: .day, value: 6, to: start) ?? start
        return (start, end)
    }

    static func displayDay(_ yyyyMMdd: String) -> String {
        guard let date = parseDay(yyyyMMdd) else { return yyyyMMdd }
        let f = DateFormatter()
        f.locale = Locale(identifier: "pl_PL")
        f.timeZone = EduVulcanHebe.warsaw
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: date).capitalized
    }
}

// MARK: - Modele aplikacji dla zmian i ocen

struct EduVulcanChange: Codable, Identifiable {
    var id: String
    var date: String      // yyyy-MM-dd
    var start: String
    var end: String
    var subject: String
    var room: String?
    var teacher: String?
    var reason: String?
    var note: String?
}

struct EduVulcanGrade: Codable, Identifiable {
    var id: String
    var subject: String
    var value: String
    var weight: Double?
    var column: String?
    var date: String?
}

enum EduVulcanCache {

    enum Key: String {
        case changes = "eduvulcan.cache.changes"
        case grades = "eduvulcan.cache.grades"
    }

    static func save<T: Encodable>(_ value: T, key: Key) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key.rawValue)
        }
    }

    static func load<T: Decodable>(_ type: T.Type, key: Key) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key.rawValue) else {
            return nil
        }
        return try? JSONDecoder().decode(type, from: data)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: Key.changes.rawValue)
        UserDefaults.standard.removeObject(forKey: Key.grades.rawValue)
    }
}

// MARK: - Odporne DTO 

private extension KeyedDecodingContainer {
    func lenient<T: Decodable>(_ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }
}

private struct HebeDate: Decodable {
    var date: String?

    enum CodingKeys: String, CodingKey { case date = "Date" }

    init(from decoder: Decoder) throws {
        if let single = try? decoder.singleValueContainer(),
           let text = try? single.decode(String.self) {
            date = text
            return
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        date = c.lenient(.date)
    }
}

private struct HebeTimeSlot: Decodable {
    var start: String?
    var end: String?
    enum CodingKeys: String, CodingKey { case start = "Start", end = "End" }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        start = c.lenient(.start)
        end = c.lenient(.end)
    }
}

private struct HebeNamed: Decodable {
    var name: String?
    enum CodingKeys: String, CodingKey { case name = "Name" }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.lenient(.name)
    }
}

private struct HebeRoom: Decodable {
    var code: String?
    enum CodingKeys: String, CodingKey { case code = "Code" }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = c.lenient(.code)
    }
}

private struct HebeTeacher: Decodable {
    var displayName: String?
    var firstName: String?
    var surname: String?
    enum CodingKeys: String, CodingKey {
        case displayName = "DisplayName", firstName = "FirstName", surname = "Surname"
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        displayName = c.lenient(.displayName)
        firstName = c.lenient(.firstName)
        surname = c.lenient(.surname)
    }

    var text: String? {
        if let displayName, !displayName.isEmpty { return displayName }
        let joined = [firstName, surname].compactMap { $0 }.joined(separator: " ")
        return joined.isEmpty ? nil : joined
    }
}

private struct HebeLessonEntry: Decodable {
    var id: Int?
    var date: HebeDate?
    var timeSlot: HebeTimeSlot?
    var room: HebeRoom?
    var teacher: HebeTeacher?
    var subject: HebeNamed?
    var event: String?
    var visible: Bool?
    var reason: String?
    var note: String?

    enum CodingKeys: String, CodingKey {
        case id = "Id", date = "Date", dateAt = "DateAt", timeSlot = "TimeSlot", room = "Room"
        case teacher = "TeacherPrimary", subject = "Subject", event = "Event"
        case visible = "Visible", reason = "Reason", note = "Note"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.lenient(.id)
        let dateAtValue: HebeDate? = c.lenient(.dateAt)
        let dateValue: HebeDate? = c.lenient(.date)
        date = dateAtValue ?? dateValue
        timeSlot = c.lenient(.timeSlot)
        room = c.lenient(.room)
        teacher = c.lenient(.teacher)
        subject = c.lenient(.subject)
        event = c.lenient(.event)
        visible = c.lenient(.visible)
        reason = c.lenient(.reason)
        note = c.lenient(.note)
    }

    var title: String {
        if let name = subject?.name, !name.isEmpty { return name }
        if let event, !event.isEmpty { return event }
        return "Lekcja"
    }
}

private struct HebeGradeColumn: Decodable {
    var name: String?
    var weight: Double?
    var subject: HebeNamed?
    enum CodingKeys: String, CodingKey { case name = "Name", weight = "Weight", subject = "Subject" }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = c.lenient(.name)
        weight = c.lenient(.weight)
        subject = c.lenient(.subject)
    }
}

private struct HebeGradeEntry: Decodable {
    var id: Int?
    var content: String?
    var contentRaw: String?
    var column: HebeGradeColumn?
    var dateCreated: HebeDate?
    enum CodingKeys: String, CodingKey {
        case id = "Id", content = "Content", contentRaw = "ContentRaw"
        case column = "Column", dateCreated = "DateCreated"
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.lenient(.id)
        content = c.lenient(.content)
        contentRaw = c.lenient(.contentRaw)
        column = c.lenient(.column)
        dateCreated = c.lenient(.dateCreated)
    }
}

// MARK: - Provider danych na żywo

struct EduVulcanLiveProvider: EduVulcanDataProvider {

    // MARK: Plan lekcji

    func fetchSchedule() async throws -> [EduVulcanAPILesson] {
        let (pupil, identity) = try EduVulcanLiveContext.requireContext()
        let range = EduVulcanLiveContext.weekRange()

        let url = try Self.byPupilURL(
            pupil,
            endpoint: EduVulcanHebe.Endpoint.schedule,
            extra: [
                ("dateFrom", EduVulcanLiveContext.dayString(range.from)),
                ("dateTo", EduVulcanLiveContext.dayString(range.to))
            ]
        )

        let data = try await EduVulcanHebeClient.get(url, identity: identity)

        guard let entries = try? JSONDecoder().decode([HebeLessonEntry].self, from: data) else {
            throw EduVulcanHebeError.decoding("plan lekcji")
        }

        return entries.compactMap { entry in
            guard entry.visible != false,
                  let dayText = entry.date?.date,
                  let day = EduVulcanLiveContext.parseDay(dayText),
                  let startText = entry.timeSlot?.start,
                  let endText = entry.timeSlot?.end,
                  let start = EduVulcanLiveContext.combine(day: day, time: startText),
                  let end = EduVulcanLiveContext.combine(day: day, time: endText)
            else {
                return nil
            }

            return EduVulcanAPILesson(
                id: entry.id.map(String.init) ?? UUID().uuidString,
                subject: entry.title,
                teacher: entry.teacher?.text,
                room: entry.room?.code,
                startTime: start,
                endTime: end,
                date: day
            )
        }
        .sorted { $0.startTime < $1.startTime }
    }

    // MARK: Zmiany w planie

    func fetchChanges() async throws -> [EduVulcanChange] {
        let (pupil, identity) = try EduVulcanLiveContext.requireContext()

        let now = Date()
        let until = EduVulcanLiveContext.calendar.date(byAdding: .day, value: 14, to: now) ?? now

        let url = try Self.byPupilURL(
            pupil,
            endpoint: EduVulcanHebe.Endpoint.scheduleChanges,
            extra: [
                ("dateFrom", EduVulcanLiveContext.dayString(now)),
                ("dateTo", EduVulcanLiveContext.dayString(until))
            ]
        )

        let data = try await EduVulcanHebeClient.get(url, identity: identity)

        guard let entries = try? JSONDecoder().decode([HebeLessonEntry].self, from: data) else {
            throw EduVulcanHebeError.decoding("zmiany w planie")
        }

        return entries.compactMap { entry in
            guard let dayText = entry.date?.date else { return nil }

            return EduVulcanChange(
                id: entry.id.map(String.init) ?? UUID().uuidString,
                date: String(dayText.prefix(10)),
                start: entry.timeSlot?.start ?? "",
                end: entry.timeSlot?.end ?? "",
                subject: entry.title,
                room: entry.room?.code,
                teacher: entry.teacher?.text,
                reason: entry.reason,
                note: entry.note
            )
        }
        .sorted { ($0.date, $0.start) < ($1.date, $1.start) }
    }

    // MARK: Oceny

    func fetchGrades() async throws -> [EduVulcanGrade] {
        let (pupil, identity) = try EduVulcanLiveContext.requireContext()

        let url = try Self.byPupilURL(pupil, endpoint: EduVulcanHebe.Endpoint.grades)
        let data = try await EduVulcanHebeClient.get(url, identity: identity)

        guard let entries = try? JSONDecoder().decode([HebeGradeEntry].self, from: data) else {
            throw EduVulcanHebeError.decoding("oceny")
        }

        return entries.compactMap { entry in
            let value = entry.content ?? entry.contentRaw ?? ""
            guard !value.isEmpty else { return nil }

            return EduVulcanGrade(
                id: entry.id.map(String.init) ?? UUID().uuidString,
                subject: entry.column?.subject?.name ?? "Inne",
                value: value,
                weight: entry.column?.weight,
                column: entry.column?.name,
                date: entry.dateCreated?.date.map { String($0.prefix(10)) }
            )
        }
        .sorted { ($0.date ?? "") > ($1.date ?? "") }
    }

    // MARK: URL

    private static func byPupilURL(
        _ pupil: EduVulcanPupil,
        endpoint: String,
        extra: [(String, String)] = []
    ) throws -> URL {

        var components = URLComponents(
            string: "\(pupil.restUrl)/\(pupil.unitSymbol)/\(endpoint)"
        )

        var items = [
            URLQueryItem(name: "unitId", value: String(pupil.unitId)),
            URLQueryItem(name: "pupilId", value: String(pupil.pupilId)),
            URLQueryItem(name: "periodId", value: String(pupil.periodId)),
            URLQueryItem(name: "pageSize", value: "500")
        ]
        items += extra.map { URLQueryItem(name: $0.0, value: $0.1) }
        components?.queryItems = items

        guard let url = components?.url else {
            throw EduVulcanHebeError.invalidURL
        }
        return url
    }
}
