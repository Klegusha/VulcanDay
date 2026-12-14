import Foundation

enum EduVulcanHebe {

    static let appName = "DzienniczekPlus 3.0"
    static let appVersion = "25.02.14 (G)"
    static let userAgent = "Dart/3.3 (dart:io)"
    static let operatingSystem = "Android"
    static let deviceModel = "VulcanDay (iOS)"
    static let versionCode = "621"
    static let apiVersion = "1"

    static let defaultHost = "https://lekcjaplus.vulcan.net.pl"

    static let tenantHostOverrides: [String: String] = [
        "lublin": "https://uonetplus-komunikacja.edu.lublin.eu"
    ]

    static let loginURL = URL(string: "https://eduvulcan.pl/")!
    static let apURL = URL(string: "https://eduvulcan.pl/api/ap")!

    /// Ręczne nadpisanie hosta (Ustawienia → Połączenie → Zaawansowane).
    static let hostOverrideKey = "eduvulcan.hostOverride"

    static var hostOverride: String? {
        let value = UserDefaults.standard.string(forKey: hostOverrideKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return (value?.isEmpty ?? true) ? nil : value
    }

    static func host(forTenant tenant: String) -> String {
        if let override = hostOverride {
            return override
        }
        return tenantHostOverrides[tenant.lowercased()] ?? defaultHost
    }

    enum Endpoint {
        static let registerJWT = "api/mobile/register/jwt"
        static let registerHebe = "api/mobile/register/hebe"
        static let schedule = "api/mobile/schedule/byPupil"
        static let scheduleChanges = "api/mobile/schedule/changes/byPupil"
        static let grades = "api/mobile/grade/byPupil"
    }

    static let warsaw = TimeZone(identifier: "Europe/Warsaw") ?? .current
}
