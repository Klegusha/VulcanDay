import Foundation

// MARK: - Zawartość https://eduvulcan.pl/api/ap

struct EduVulcanAP: Decodable {
    let success: Bool
    let tokens: [String]
    let errorMessage: String?

    enum CodingKeys: String, CodingKey {
        case success = "Success"
        case tokens = "Tokens"
        case errorMessage = "ErrorMessage"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        success = (try? c.decode(Bool.self, forKey: .success)) ?? false
        tokens = (try? c.decode([String].self, forKey: .tokens)) ?? []
        errorMessage = try? c.decodeIfPresent(String.self, forKey: .errorMessage)
    }
}

enum EduVulcanAPError: LocalizedError {
    case unreadable
    case notLoggedIn(String?)
    case noTokens
    case badToken
    case timeout

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return "Nie udało się odczytać odpowiedzi z eduvulcan.pl/api/ap. Upewnij się, że jesteś zalogowany."
        case .notLoggedIn(let message):
            return "eduVULCAN nie potwierdził logowania" + (message.map { ": \($0)" } ?? ".")
        case .noTokens:
            return "Konto nie zwróciło żadnych tokenów dostępu."
        case .badToken:
            return "Token dostępu ma nieoczekiwany format."
        case .timeout:
            return "Przekroczono czas oczekiwania na stronę /api/ap. Zaloguj się i spróbuj ponownie."
        }
    }
}

enum EduVulcanAPParser {

    /// Przyjmuje czysty JSON albo cały HTML strony (z polem <input id='ap' value='...'>).
    static func parse(_ raw: String) throws -> EduVulcanAP {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let jsonString = extractInputValue(from: trimmed) ?? trimmed

        guard let data = jsonString.data(using: .utf8),
              let ap = try? JSONDecoder().decode(EduVulcanAP.self, from: data)
        else {
            throw EduVulcanAPError.unreadable
        }

        guard ap.success else {
            throw EduVulcanAPError.notLoggedIn(ap.errorMessage)
        }
        guard !ap.tokens.isEmpty else {
            throw EduVulcanAPError.noTokens
        }
        return ap
    }

    private static func extractInputValue(from html: String) -> String? {
        let pattern = #"id=['"]ap['"][^>]*value=(['"])([\s\S]*?)\1"#

        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(
                in: html,
                range: NSRange(html.startIndex..., in: html)
              ),
              match.numberOfRanges >= 3,
              let range = Range(match.range(at: 2), in: html)
        else {
            return nil
        }

        return String(html[range])
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&amp;", with: "&")
    }
}

// MARK: - JWT

enum EduVulcanJWT {

    static func tenant(of token: String) throws -> String {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { throw EduVulcanAPError.badToken }

        var base64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }

        guard let data = Data(base64Encoded: base64),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tenant = object["tenant"] as? String,
              !tenant.isEmpty
        else {
            throw EduVulcanAPError.badToken
        }
        return tenant
    }
}
