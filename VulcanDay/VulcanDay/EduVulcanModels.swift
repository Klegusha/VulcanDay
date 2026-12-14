
import Foundation

// MARK: - API Lesson

struct EduVulcanAPILesson: Codable, Identifiable {

    var id: String
    var subject: String
    var teacher: String?
    var room: String?
    var startTime: Date
    var endTime: Date
    var date: Date

}

// MARK: - API Schedule Response

struct EduVulcanScheduleResponse: Codable {

    var lessons: [EduVulcanAPILesson]

}

// MARK: - API Error Response

struct EduVulcanAPIErrorResponse: Codable {

    var message: String?
    var error: String?
}


extension EduVulcanAPILesson {

    func toLesson() -> Lesson {

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pl_PL")
        formatter.timeZone = EduVulcanHebe.warsaw
        formatter.dateFormat = "HH:mm"

        let timeRange =
            "\(formatter.string(from: startTime)) – " +
            "\(formatter.string(from: endTime))"

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.locale = Locale(identifier: "pl_PL")
        weekdayFormatter.timeZone = EduVulcanHebe.warsaw
        weekdayFormatter.dateFormat = "EEEE"

        let day = weekdayFormatter.string(from: date)
            .capitalized

        return Lesson(
            day: day,
            time: timeRange,
            name: subject,
            room: room ?? "Brak sali",
            teacher: teacher ?? "Brak nauczyciela"
        )
    }
}
