
import Foundation
import Security
import X509
import SwiftASN1
import Crypto

enum EduVulcanCertificate {

    enum CertificateError: Error {
        case publicKeyUnavailable
        case unsupportedKey
    }

    static func publicKey() throws -> SecKey {
        let privateKey = try EduVulcanDeviceKeys.privateKey()

        guard let key = SecKeyCopyPublicKey(privateKey) else {
            throw CertificateError.publicKeyUnavailable
        }

        return key
    }

    static func publicKeyData() throws -> Data {
        let key = try publicKey()

        var error: Unmanaged<CFError>?

        guard let data = SecKeyCopyExternalRepresentation(
            key,
            &error
        ) as Data? else {
            throw CertificateError.unsupportedKey
        }

        return data
    }
    
    static func publicKeyInformation() throws -> String {
        let key = try publicKey()

        guard let attributes = SecKeyCopyAttributes(key) as? [String: Any] else {
            throw CertificateError.unsupportedKey
        }

        let keySize = attributes[kSecAttrKeySizeInBits as String] as? Int ?? 0
        let keyType = attributes[kSecAttrKeyType as String] as? String ?? "Nieznany"

        return """
        Typ klucza: \(keyType == (kSecAttrKeyTypeRSA as String) ? "RSA" : keyType)
        Rozmiar: \(keySize) bitów
        """
    }
    
    static func publicKeyPKCS1DER() throws -> Data {
        let key = try publicKey()

        var error: Unmanaged<CFError>?

        guard let data = SecKeyCopyExternalRepresentation(
            key,
            &error
        ) as Data? else {
            throw CertificateError.unsupportedKey
        }

        return data
    }
    
    static func publicKeyBase64() throws -> String {
        let data = try publicKeyPKCS1DER()
        return data.base64EncodedString()
    }

    
    
    static func publicKeyDERInformation() throws -> String {
        let data = try publicKeyPKCS1DER()

        return """
        DER size: \(data.count) bytes
        First bytes: \(data.prefix(8).map {
            String(format: "%02X", $0)
        }.joined(separator: " "))
        """
    }


    
    static func validatePublicKeyDER() throws -> String {
        let data = try publicKeyPKCS1DER()

        guard !data.isEmpty else {
            throw CertificateError.unsupportedKey
        }

        let firstByte = data.first ?? 0

        return """
        Format: DER
        Rozmiar: \(data.count) bajtów
        Pierwszy bajt: \(String(format: "%02X", firstByte))
        Klucz publiczny: dostępny
        """
    }
    
    
    static func publicKeyDERFormat() throws -> String {
        let data = try publicKeyPKCS1DER()

        guard data.count >= 2 else {
            throw CertificateError.unsupportedKey
        }

        let format: String

        if data.first == 0x30 {
            format = "ASN.1 SEQUENCE — struktura DER"
        } else {
            format = "Nieoczekiwany format"
        }

        return """
        Format: \(format)
        Rozmiar: \(data.count) bajtów
        """
    }
    
    static func inspectASN1() throws -> String {
        let data = try publicKeyPKCS1DER()

        return """
        ASN.1 data available
        Size: \(data.count) bytes
        Root tag: \(String(format: "%02X", data[0]))
        """
    }
    
    static func validateRSAKey() throws -> Bool {
        let key = try publicKey()

        guard SecKeyGetBlockSize(key) == 256 else {
            return false
        }

        let data = try publicKeyPKCS1DER()

        guard data.count == 270,
              data.first == 0x30 else {
            return false
        }

        return true
    }
    
    static func parsePublicKeyDER() throws -> String {
        let data = try publicKeyPKCS1DER()

        let root = try DER.parse(Array(data))

        guard root.identifier == .sequence else {
            throw CertificateError.unsupportedKey
        }

        return """
        ASN.1: poprawny
        DER: poprawny
        Rozmiar: \(data.count) bajtów
        Główny element: SEQUENCE
        """
    }
    
    static func publicKeySPKIDER() throws -> Data {
        let pkcs1 = try publicKeyPKCS1DER()

        // AlgorithmIdentifier: rsaEncryption + NULL
        let algorithmIdentifier = Data([
            0x30, 0x0D,
            0x06, 0x09,
            0x2A, 0x86, 0x48, 0x86,
            0xF7, 0x0D, 0x01, 0x01, 0x01,
            0x05, 0x00
        ])

        // BIT STRING: pierwszy bajt oznacza 0 nieużywanych bitów
        var bitStringContent = Data([0x00])
        bitStringContent.append(pkcs1)

        let bitString = derElement(
            tag: 0x03,
            content: bitStringContent
        )

        var sequenceContent = algorithmIdentifier
        sequenceContent.append(bitString)

        return derElement(
            tag: 0x30,
            content: sequenceContent
        )
    }

    private static func derElement(
        tag: UInt8,
        content: Data
    ) -> Data {
        var result = Data([tag])
        result.append(contentsOf: derLength(content.count))
        result.append(content)
        return result
    }

    private static func derLength(_ length: Int) -> [UInt8] {
        if length < 128 {
            return [UInt8(length)]
        }

        var value = length
        var bytes: [UInt8] = []

        while value > 0 {
            bytes.insert(UInt8(value & 0xFF), at: 0)
            value >>= 8
        }

        return [0x80 | UInt8(bytes.count)] + bytes
    }

    static func x509KeyInformation() throws -> String {
        let secKey = try EduVulcanDeviceKeys.privateKey()

        let x509PrivateKey = try Certificate.PrivateKey(secKey)

        return """
        X.509 PrivateKey: utworzony
        PublicKey: dostępny
        Źródło: iOS Keychain
        Klucz prywatny: nie został wyeksportowany
        """
    }

    
    static func createSelfSignedCertificate() throws -> Certificate {
        let configuration =
            EduVulcanCertificateConfiguration.deviceCertificate()

        let secKey = try EduVulcanDeviceKeys.privateKey()

        let privateKey = try Certificate.PrivateKey(secKey)

        let name = try DistinguishedName {
            CommonName(configuration.commonName)
        }

        let certificate = try Certificate(
            version: .v3,
            serialNumber: Certificate.SerialNumber(),
            publicKey: privateKey.publicKey,
            notValidBefore: configuration.validFrom,
            notValidAfter: configuration.validUntil,
            issuer: name,
            subject: name,
            extensions: Certificate.Extensions {},
            issuerPrivateKey: privateKey
        )

        return certificate
    }
    
    
    
    static func certificateDER() throws -> Data {
        let certificate = try createSelfSignedCertificate()

        var serializer = DER.Serializer()
        try serializer.serialize(certificate)

        return Data(serializer.serializedBytes)
    }


    
    static func certificatePEM() throws -> String {
        let certificate = try createSelfSignedCertificate()
        let pemDocument = try certificate.serializeAsPEM()

        return pemDocument.pemString
    }

    
    
    static func verifyStoredCertificate() throws -> String {
        guard let storedData = try EduVulcanCertificateStore.load() else {
            throw CertificateError.unsupportedKey
        }

        let node = try DER.parse(Array(storedData))

        let certificate = try Certificate(
            derEncoded: node,
            withIdentifier: .sequence
        )

        let deviceKey = try EduVulcanDeviceKeys.privateKey()
        let devicePrivateKey = try Certificate.PrivateKey(deviceKey)

        guard certificate.publicKey == devicePrivateKey.publicKey else {
            throw CertificateError.unsupportedKey
        }

        return """
        CERTYFIKAT X.509

        DER: poprawny
        Klucz publiczny: zgodny z urządzeniem
        Certyfikat: odczytany z Keychain
        """
    }

    
    static func certificateFingerprint() throws -> String {
        guard let certificateData = try EduVulcanCertificateStore.load() else {
            throw CertificateError.unsupportedKey
        }

        let hash = SHA256.hash(data: certificateData)

        return hash.map {
            String(format: "%02X", $0)
        }.joined()
    }






}
