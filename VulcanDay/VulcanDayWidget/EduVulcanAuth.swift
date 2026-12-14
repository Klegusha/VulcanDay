
import Foundation
import Security

// MARK: - Keychain Storage

enum EduVulcanKeychain {

    private static let service =
        Bundle.main.bundleIdentifier ?? "com.artem.VulcanDay"

    enum KeychainError: Error {
        case operationFailed(OSStatus)
    }

    // MARK: Save

    static func save(_ data: Data, account: String) throws {

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let updateAttributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(
            query as CFDictionary,
            updateAttributes as CFDictionary
        )

        if updateStatus == errSecSuccess {
            return
        }

        guard updateStatus == errSecItemNotFound else {
            throw KeychainError.operationFailed(updateStatus)
        }

        var newItem = query
        newItem[kSecValueData as String] = data
        newItem[kSecAttrAccessible as String] =
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(
            newItem as CFDictionary,
            nil
        )

        guard addStatus == errSecSuccess else {
            throw KeychainError.operationFailed(addStatus)
        }
    }

    // MARK: Read

    static func read(account: String) throws -> Data? {

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?

        let status = SecItemCopyMatching(
            query as CFDictionary,
            &result
        )

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw KeychainError.operationFailed(status)
        }

        return result as? Data
    }

    // MARK: Delete

    static func delete(account: String) throws {

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess ||
              status == errSecItemNotFound else {
            throw KeychainError.operationFailed(status)
        }
    }
}

// MARK: - Device RSA Keys

enum EduVulcanDeviceKeys {

    private static let tag =
        "com.artem.VulcanDay.eduVulcan.device.rsa"
        .data(using: .utf8)!

    enum KeyError: Error {
        case generationFailed
        case publicKeyUnavailable
        case exportFailed
        case invalidKeyAttributes
    }

    // MARK: Private Key

    static func privateKey() throws -> SecKey {

        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrApplicationTag as String: tag,
            kSecReturnRef as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?

        let status = SecItemCopyMatching(
            query as CFDictionary,
            &result
        )

        if status == errSecSuccess {

            guard let result = result,
                  CFGetTypeID(result) == SecKeyGetTypeID() else {
                throw KeyError.generationFailed
            }

            return result as! SecKey
        }

        guard status == errSecItemNotFound else {
            throw EduVulcanKeychain.KeychainError
                .operationFailed(status)
        }

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits as String: 2048,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: tag,
                kSecAttrAccessible as String:
                    kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            ]
        ]

        var error: Unmanaged<CFError>?

        guard let key = SecKeyCreateRandomKey(
            attributes as CFDictionary,
            &error
        ) else {
            throw KeyError.generationFailed
        }

        return key
    }

    // MARK: Public Key

    static func publicKeyData() throws -> Data {

        let privateKey = try privateKey()

        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            throw KeyError.publicKeyUnavailable
        }

        var error: Unmanaged<CFError>?

        guard let data = SecKeyCopyExternalRepresentation(
            publicKey,
            &error
        ) as Data? else {
            throw KeyError.exportFailed
        }

        return data
    }
    
    // MARK: - RSA Signature

    static func sign(_ data: Data) throws -> Data {

        let key = try privateKey()

        let algorithm: SecKeyAlgorithm = .rsaSignatureMessagePKCS1v15SHA256

        guard SecKeyIsAlgorithmSupported(
            key,
            .sign,
            algorithm
        ) else {
            throw KeyError.generationFailed
        }

        var error: Unmanaged<CFError>?

        guard let signature = SecKeyCreateSignature(
            key,
            algorithm,
            data as CFData,
            &error
        ) as Data? else {
            throw KeyError.exportFailed
        }

        return signature
    }
    
    // MARK: - RSA Signature Verification

    static func verify(
        signature: Data,
        for data: Data
    ) throws -> Bool {

        let privateKey = try privateKey()

        guard let publicKey = SecKeyCopyPublicKey(privateKey) else {
            throw KeyError.publicKeyUnavailable
        }

        let algorithm: SecKeyAlgorithm = .rsaSignatureMessagePKCS1v15SHA256

        guard SecKeyIsAlgorithmSupported(
            publicKey,
            .verify,
            algorithm
        ) else {
            throw KeyError.generationFailed
        }

        var error: Unmanaged<CFError>?

        let isValid = SecKeyVerifySignature(
            publicKey,
            algorithm,
            data as CFData,
            signature as CFData,
            &error
        )

        return isValid
    }



    // MARK: Key Information

    static func keyInformation() throws -> String {

        let key = try privateKey()

        guard let attributes = SecKeyCopyAttributes(key) as? [String: Any] else {
            throw KeyError.invalidKeyAttributes
        }

        let keySize = attributes[
            kSecAttrKeySizeInBits as String
        ] as? Int ?? 0

        let keyType = attributes[
            kSecAttrKeyType as String
        ] as? String

        let keyTypeDescription: String

        if keyType == (kSecAttrKeyTypeRSA as String) {
            keyTypeDescription = "RSA"
        } else {
            keyTypeDescription = "Inny / nieznany"
        }

        return """
        Typ klucza: \(keyTypeDescription)
        Rozmiar: \(keySize) bitów
        Klucz prywatny: Keychain
        """
    }
    static func certificateSigningKey() throws -> SecKey {
        try privateKey()
    }
}

// MARK: - Security Test

enum EduVulcanSecurityTest {

    static func run() throws -> String {

        let publicKey = try EduVulcanDeviceKeys.publicKeyData()

        guard !publicKey.isEmpty else {
            return "BŁĄD: pusty klucz publiczny"
        }
        
        // Test podpisywania RSA

        let message = Data(
            "VulcanDay RSA Signature Test".utf8
        )

        let signature = try EduVulcanDeviceKeys.sign(message)
        
        let isSignatureValid = try EduVulcanDeviceKeys.verify(
            signature: signature,
            for: message
        )

        guard isSignatureValid else {
            throw EduVulcanDeviceKeys.KeyError.exportFailed
        }


        guard !signature.isEmpty else {
            throw EduVulcanDeviceKeys.KeyError.exportFailed
        }


        let testAccount = "vulcanday.security.test"
        let testData = Data("VulcanDayTest".utf8)

        try EduVulcanKeychain.save(
            testData,
            account: testAccount
        )

        guard let loadedData = try EduVulcanKeychain.read(
            account: testAccount
        ) else {
            throw EduVulcanKeychain.KeychainError
                .operationFailed(errSecItemNotFound)
        }

        guard loadedData == testData else {
            throw EduVulcanKeychain.KeychainError
                .operationFailed(errSecDecode)
        }

        try EduVulcanKeychain.delete(account: testAccount)

        return """
        TEST ZAKOŃCZONY

        RSA: OK
        Klucz publiczny: \(publicKey.count) bajtów
        Keychain zapis: OK
        Keychain odczyt: OK
        Keychain usuwanie: OK
        RSA podpis: OK
        RSA weryfikacja podpisu: OK
        Długość podpisu: \(signature.count) bajtów
        """
    }
}
