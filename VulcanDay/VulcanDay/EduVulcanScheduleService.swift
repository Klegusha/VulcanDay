
import Foundation

final class EduVulcanScheduleService {

    private let provider: any EduVulcanDataProvider

    init(provider: any EduVulcanDataProvider) {
        self.provider = provider
    }

    func fetchLessons() async throws -> [Lesson] {

        let apiLessons = try await provider.fetchSchedule()

        return apiLessons.map { apiLesson in
            apiLesson.toLesson()
        }
    }
}
