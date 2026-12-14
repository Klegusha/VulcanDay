
import Foundation

protocol EduVulcanDataProvider {

    func fetchSchedule() async throws -> [EduVulcanAPILesson]

}
