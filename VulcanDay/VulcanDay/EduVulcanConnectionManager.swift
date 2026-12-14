
import Foundation

enum EduVulcanConnectionManager {

    enum ConnectionStatus: Equatable {
        case notConnected
        case sessionStored
    }

    // Sprawdzanie lokalnego statusu połączenia
    static func status() throws -> ConnectionStatus {

        let hasSession = try EduVulcanSessionStore.hasSession()

        if hasSession {
            return .sessionStored
        }

        return .notConnected
    }

    // Rozłączenie i usunięcie zapisanej sesji
    static func disconnect() throws {
        try EduVulcanSessionStore.clear()
    }
}
