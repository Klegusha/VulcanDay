
import Foundation

struct EduVulcanCertificateConfiguration {

    let commonName: String
    let validFrom: Date
    let validUntil: Date

    static func deviceCertificate() -> Self {
        let now = Date()

        let calendar = Calendar(identifier: .gregorian)

        // Jak w projekcie odniesienia: długi okres ważności i taka sama nazwa podmiotu.
        let expiration = calendar.date(
            byAdding: .year,
            value: 20,
            to: now
        ) ?? now

        return Self(
            commonName: "APP_CERTIFICATE CA Certificate",
            validFrom: now,
            validUntil: expiration
        )
    }
}
