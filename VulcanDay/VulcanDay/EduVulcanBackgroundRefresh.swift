import Foundation
import BackgroundTasks

enum EduVulcanBackgroundRefresh {

    static let identifier = "com.artem.VulcanDay.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 60 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run() async {
        schedule()

        guard (try? EduVulcanConnectionManager.status()) == .sessionStored else { return }
        _ = try? await EduVulcanSync.syncAll()
    }
}
