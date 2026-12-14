
import Foundation

// MARK: - API Errors

enum EduVulcanAPIError: Error, LocalizedError {

    case invalidURL
    case insecureConnection
    case invalidResponse
    case httpError(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Nieprawidłowy adres URL."

        case .insecureConnection:
            return "Połączenie HTTPS jest wymagane."

        case .invalidResponse:
            return "Nieprawidłowa odpowiedź serwera."

        case .httpError(let code):
            return "Serwer zwrócił kod HTTP: \(code)."
        }
    }
}

// MARK: - API Client

struct EduVulcanAPI {

    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: Request

    func request(
        url: URL,
        method: String = "GET"
    ) async throws -> Data {

        guard url.scheme?.lowercased() == "https" else {
            throw EduVulcanAPIError.insecureConnection
        }

        var request = URLRequest(url: url)

        request.httpMethod = method
        request.timeoutInterval = 20

        let (data, response) = try await session.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw EduVulcanAPIError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw EduVulcanAPIError.httpError(
                httpResponse.statusCode
            )
        }

        return data
    }
}
