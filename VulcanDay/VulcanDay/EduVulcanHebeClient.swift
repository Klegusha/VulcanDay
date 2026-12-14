import Foundation

// MARK: - Errors

enum EduVulcanHebeError: LocalizedError {
    case invalidURL
    case transport(String)
    case http(Int, String)
    case api(Int, String)
    case notRegistered
    case noPupils
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Nieprawidłowy adres API."
        case .transport(let message):
            return "Błąd połączenia: \(message)"
        case .http(let code, let snippet):
            var text = "Serwer zwrócił HTTP \(code)."
            if code == 404 {
                text += " Możliwe, że host API jest nieprawidłowy dla Twojej szkoły (Ustawienia → Połączenie → Zaawansowane)."
            }
            if !snippet.isEmpty { text += " Odpowiedź: \(snippet)" }
            return text
        case .api(let code, let message):
            return "eduVULCAN odrzucił żądanie (kod \(code)): \(message)"
        case .notRegistered:
            return "To urządzenie nie jest połączone z kontem eduVULCAN. Połącz konto w Ustawieniach."
        case .noPupils:
            return "Konto nie zwróciło żadnego ucznia."
        case .decoding(let what):
            return "Nie udało się odczytać danych (\(what)). Podgląd odpowiedzi znajdziesz w Ustawieniach → Podgląd odpowiedzi API."
        }
    }
}



enum EduVulcanDebug {

    private static let key = "eduvulcan.debug.responses"

    static func record(label: String, body: String) {
        var all = load()
        all[label] = String(body.prefix(30_000))
        UserDefaults.standard.set(all, forKey: key)
    }

    static func load() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: key) as? [String: String] ?? [:]
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}

// MARK: - Klient podpisanych żądań Hebe

enum EduVulcanHebeClient {

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = EduVulcanEnvironment.timeout
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration)
    }()

    static func get(
        _ url: URL,
        identity: EduVulcanIdentity
    ) async throws -> Data {
        try await send(url, method: "GET", body: nil, identity: identity)
    }

    static func post(
        _ url: URL,
        envelope: [String: Any],
        identity: EduVulcanIdentity
    ) async throws -> Data {
        let wrapped = wrap(envelope)

        guard let body = try? JSONSerialization.data(
            withJSONObject: wrapped,
            options: [.withoutEscapingSlashes]
        ) else {
            throw EduVulcanHebeError.decoding("treść żądania")
        }

        return try await send(url, method: "POST", body: body, identity: identity)
    }

    // MARK: Private

    private static func wrap(_ envelope: [String: Any]) -> [String: Any] {
        [
            "AppName": EduVulcanHebe.appName,
            "AppVersion": EduVulcanHebe.appVersion,
            "Envelope": envelope,
            "NotificationToken": "",
            "API": Int(EduVulcanHebe.apiVersion) ?? 1,
            "RequestId": UUID().uuidString.lowercased(),
            "Timestamp": Int(Date().timeIntervalSince1970),
            "TimestampFormatted": formattedNow()
        ]
    }

    private static func formattedNow() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter.string(from: Date())
    }

    private static func send(
        _ url: URL,
        method: String,
        body: Data?,
        identity: EduVulcanIdentity
    ) async throws -> Data {

        guard url.scheme == "https" else { throw EduVulcanHebeError.invalidURL }

        let dateGmt = EduVulcanRequestSigner.currentGMTDate()
        let bodyString = body.flatMap { String(data: $0, encoding: .utf8) }

        let signature = try EduVulcanRequestSigner.signRequest(
            fingerprint: identity.thumbprint,
            body: bodyString,
            url: url,
            dateGmt: dateGmt
        )

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.httpBody = body

        request.setValue("*/*", forHTTPHeaderField: "accept")
        request.setValue("UTF-8", forHTTPHeaderField: "accept-charset")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(EduVulcanHebe.userAgent, forHTTPHeaderField: "user-agent")
        request.setValue(EduVulcanHebe.apiVersion, forHTTPHeaderField: "vapi")
        request.setValue(dateGmt, forHTTPHeaderField: "vdate")
        request.setValue(EduVulcanHebe.deviceModel, forHTTPHeaderField: "vdevicemodel")
        request.setValue(EduVulcanHebe.operatingSystem, forHTTPHeaderField: "vos")
        request.setValue(EduVulcanHebe.versionCode, forHTTPHeaderField: "vversioncode")
        request.setValue(signature.signatureHeader, forHTTPHeaderField: "signature")
        request.setValue(signature.canonicalUrl, forHTTPHeaderField: "vcanonicalurl")
        if let digest = signature.digestHeader {
            request.setValue(digest, forHTTPHeaderField: "digest")
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw EduVulcanHebeError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw EduVulcanHebeError.transport("brak odpowiedzi HTTP")
        }

        let text = String(data: data, encoding: .utf8) ?? ""
        EduVulcanDebug.record(label: url.path, body: text)

        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw EduVulcanHebeError.http(http.statusCode, String(text.prefix(200)))
        }

        if let status = object["Status"] as? [String: Any],
           let code = status["Code"] as? Int,
           code != 0 {
            throw EduVulcanHebeError.api(code, status["Message"] as? String ?? "")
        }

        guard (200...299).contains(http.statusCode) else {
            throw EduVulcanHebeError.http(http.statusCode, String(text.prefix(200)))
        }

        let envelope = object["Envelope"] ?? NSNull()
        return (try? JSONSerialization.data(
            withJSONObject: envelope,
            options: [.fragmentsAllowed]
        )) ?? Data("null".utf8)
    }
}
