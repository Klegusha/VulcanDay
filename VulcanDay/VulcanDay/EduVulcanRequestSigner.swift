
import Foundation
import CryptoKit

struct EduVulcanSignatureResult {
    let digestHeader: String?
    let canonicalUrl: String
    let signatureHeader: String
}

enum EduVulcanRequestSigner {

    static func signRequest(
        fingerprint: String,
        body: String?,
        url: URL,
        dateGmt: String? = nil
    ) throws -> EduVulcanSignatureResult {

        let requestDate = dateGmt ?? currentGMTDate()

        let canonicalUrl = try getCanonicalUrl(from: url)

        let hasBody = !(body?.isEmpty ?? true)
        var digest = ""

        if hasBody, let body {
            let hash = SHA256.hash(data: Data(body.utf8))
            digest = Data(hash).base64EncodedString()
        }

        var headerNames = ["vCanonicalUrl"]
        var headerValues = canonicalUrl

        if hasBody {
            headerNames.append("Digest")
            headerValues += digest
        }

        headerNames.append("vDate")
        headerValues += requestDate

        let signatureData = try EduVulcanDeviceKeys.sign(
            Data(headerValues.utf8)
        )
        let signatureBase64 = signatureData.base64EncodedString()

        let signatureHeader =
            "keyId=\"\(fingerprint)\",headers=\"\(headerNames.joined(separator: " "))\",algorithm=\"sha256withrsa\",signature=Base64(sha256withrsa(\(signatureBase64)))"

        return EduVulcanSignatureResult(
            digestHeader: hasBody ? "SHA-256=\(digest)" : nil,
            canonicalUrl: canonicalUrl,
            signatureHeader: signatureHeader
        )
    }

    private static func getCanonicalUrl(from url: URL) throws -> String {

        let fullUrl = url.absoluteString

        guard let range = fullUrl.range(of: "api/mobile/") else {
            throw EduVulcanNetworkError.invalidURL
        }

        let path = String(fullUrl[range.lowerBound...])

        let allowedCharacters = CharacterSet(
            charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.!~*'()"
        )

        guard let encoded = path.addingPercentEncoding(
            withAllowedCharacters: allowedCharacters
        ) else {
            throw EduVulcanNetworkError.invalidURL
        }

        return encoded.lowercased()
    }

    static func currentGMTDate() -> String {

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"

        return formatter.string(from: Date())
    }
}
