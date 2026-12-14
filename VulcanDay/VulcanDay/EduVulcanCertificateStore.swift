
import Foundation

enum EduVulcanCertificateStore {

    private static let account = "eduVulcan.certificate.der"

    static func save(_ certificate: Data) throws {
        try EduVulcanKeychain.save(certificate, account: account)
    }

    static func load() throws -> Data? {
        try EduVulcanKeychain.read(account: account)
    }

    static func delete() throws {
        try EduVulcanKeychain.delete(account: account)
    }

    static func loadOrCreate() throws -> Data {
        if let existingCertificate = try load(),
           !existingCertificate.isEmpty {
            return existingCertificate
        }

        let certificate = try EduVulcanCertificate.certificateDER()
        try save(certificate)

        return certificate
    }
}
