
import Foundation

enum EduVulcanNetworkError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(Int)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Nieprawidłowy adres URL."
        case .invalidResponse:
            return "Nieprawidłowa odpowiedź serwera."
        case .httpError(let code):
            return "Błąd HTTP: \(code)"
        case .decodingFailed:
            return "Nie udało się odczytać odpowiedzi JSON."
        }
    }
}

enum EduVulcanEnvironment {

    static let portalURL = URL(
        string: "https://uczen.eduvulcan.pl"
    )!

    static let mainPortalURL = URL(
        string: "https://eduvulcan.pl"
    )

    static let timeout: TimeInterval = 30
}

final class EduVulcanAPIClient {

    static let shared = EduVulcanAPIClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.ephemeral

        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy =
            .reloadIgnoringLocalCacheData

        self.session = URLSession(configuration: configuration)
    }

    // MARK: - HTTP Request

    func request(
        url: URL,
        method: String = "GET",
        body: Data? = nil,
        headers: [String: String] = [:]
    ) async throws -> Data {

        guard url.scheme == "https",
              url.host != nil else {
            throw EduVulcanNetworkError.invalidURL
        }

        var request = URLRequest(url: url)

        request.httpMethod = method
        request.httpBody = body
        request.timeoutInterval = EduVulcanEnvironment.timeout

        request.setValue(
            "application/json",
            forHTTPHeaderField: "Accept"
        )

        if body != nil {
            request.setValue(
                "application/json",
                forHTTPHeaderField: "Content-Type"
            )
        }

        for (field, value) in headers {
            request.setValue(
                value,
                forHTTPHeaderField: field
            )
        }

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw EduVulcanNetworkError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw EduVulcanNetworkError.httpError(
                httpResponse.statusCode
            )
        }

        return data
    }

    // MARK: - JSON Encoding

    func encode<T: Encodable>(_ value: T) throws -> Data {
        do {
            return try JSONEncoder().encode(value)
        } catch {
            throw EduVulcanNetworkError.decodingFailed
        }
    }

    // MARK: - JSON Decoding

    func decode<T: Decodable>(
        _ type: T.Type,
        from data: Data
    ) throws -> T {

        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw EduVulcanNetworkError.decodingFailed
        }
    }

    // MARK: - Portal Connection Test

    func checkPortal() async throws -> String {

        let data = try await request(
            url: EduVulcanEnvironment.portalURL
        )

        return """
        Połączenie z portalem ucznia działa.

        Otrzymano odpowiedź HTTP.
        Rozmiar odpowiedzi: \(data.count) bajtów
        """
    }
}
