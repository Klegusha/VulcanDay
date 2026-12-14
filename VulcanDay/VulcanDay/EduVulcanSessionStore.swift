
import Foundation

enum EduVulcanSessionStore {

    private static let account = "eduVulcan.session"

    static func save(_ session: Data) throws {
        try EduVulcanKeychain.save(
            session,
            account: account
        )
    }

    static func load() throws -> Data? {
        try EduVulcanKeychain.read(
            account: account
        )
    }

    static func clear() throws {
        try EduVulcanKeychain.delete(
            account: account
        )
    }

    static func hasSession() throws -> Bool {
        guard let data = try load() else {
            return false
        }

        return !data.isEmpty
    }
}
