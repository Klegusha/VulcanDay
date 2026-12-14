import Foundation
import WidgetKit

enum EduVulcanSync {

    static let didUpdate = Notification.Name("VulcanDayDataUpdated")

    private static let lastSuccessKey = "eduvulcan.sync.lastSuccess"
    private static let lastAttemptKey = "eduvulcan.sync.lastAttempt"
    private static let lastErrorKey = "eduvulcan.sync.lastError"

    static var lastSuccess: Date? {
        let value = UserDefaults.standard.double(forKey: lastSuccessKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    static var lastError: String? {
        UserDefaults.standard.string(forKey: lastErrorKey)
    }

    static func syncIfStale(minInterval: TimeInterval = 600) async {
        guard (try? EduVulcanConnectionManager.status()) == .sessionStored else { return }

        let last = UserDefaults.standard.double(forKey: lastAttemptKey)
        if last > 0, Date().timeIntervalSince1970 - last < minInterval { return }

        _ = try? await syncAll()
    }

    @discardableResult
    static func syncAll() async throws -> String {
        let defaults = UserDefaults.standard
        defaults.set(Date().timeIntervalSince1970, forKey: lastAttemptKey)

        let provider = EduVulcanLiveProvider()
        var notes: [String] = []

        let lessons: [Lesson]
        do {
            lessons = try await EduVulcanScheduleService(provider: provider).fetchLessons()
        } catch {
            defaults.set(error.localizedDescription, forKey: lastErrorKey)
            throw error
        }

        SharedLessons.save(lessons)

        do {
            EduVulcanCache.save(try await provider.fetchChanges(), key: .changes)
        } catch {
            notes.append("zmiany: \(error.localizedDescription)")
        }

        do {
            EduVulcanCache.save(try await provider.fetchGrades(), key: .grades)
        } catch {
            notes.append("oceny: \(error.localizedDescription)")
        }

        defaults.set(Date().timeIntervalSince1970, forKey: lastSuccessKey)
        if notes.isEmpty {
            defaults.removeObject(forKey: lastErrorKey)
        } else {
            defaults.set(notes.joined(separator: "\n"), forKey: lastErrorKey)
        }

        await MainActor.run {
            NotificationCenter.default.post(name: didUpdate, object: nil)
        }

        return "Pobrano lekcji: \(lessons.count)."
    }

    static func clearAll() {
        EduVulcanCache.clear()
        let shared = UserDefaults(suiteName: SharedLessons.groupID)
        shared?.removeObject(forKey: SharedLessons.storageKey)
        shared?.removeObject(forKey: SharedLessons.updatedKey)
        UserDefaults.standard.removeObject(forKey: lastSuccessKey)
        UserDefaults.standard.removeObject(forKey: lastAttemptKey)
        UserDefaults.standard.removeObject(forKey: lastErrorKey)
        WidgetCenter.shared.reloadAllTimelines()
        NotificationCenter.default.post(name: didUpdate, object: nil)
    }
}
 
