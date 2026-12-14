import Foundation
import CryptoKit

struct EduVulcanIdentity {

    let certificateBase64: String
    let thumbprint: String

    static func load() throws -> EduVulcanIdentity {
        let der = try EduVulcanCertificateStore.loadOrCreate()
        return make(from: der)
    }

    /// Nowy certyfikat (ten sam klucz RSA z Keychain) — używany przy każdym łączeniu konta.
    static func createFresh() throws -> EduVulcanIdentity {
        try? EduVulcanCertificateStore.delete()
        return try load()
    }

    private static func make(from der: Data) -> EduVulcanIdentity {
        let digest = Insecure.SHA1.hash(data: der)
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return EduVulcanIdentity(
            certificateBase64: der.base64EncodedString(),
            thumbprint: hex
        )
    }
}
