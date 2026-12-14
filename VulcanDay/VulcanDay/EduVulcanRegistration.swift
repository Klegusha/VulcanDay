import Foundation

// MARK: - Zapisana sesja

struct EduVulcanPupil: Codable, Identifiable, Hashable {
    var id: Int { pupilId }

    let pupilId: Int
    let firstName: String
    let lastName: String
    let className: String
    let unitName: String
    let unitId: Int
    let unitSymbol: String
    let periodId: Int
    let restUrl: String
}

struct EduVulcanStoredSession: Codable {
    var pupils: [EduVulcanPupil]
    var tenants: [String]
    var thumbprint: String
    var connectedAt: Date
}

// MARK: - Rejestracja urządzenia

enum EduVulcanRegistration {

    private struct PupilDTO: Decodable {
        struct P: Decodable { let Id: Int; let FirstName: String?; let Surname: String? }
        struct U: Decodable { let Id: Int; let Symbol: String; let Name: String?; let DisplayName: String? }
        struct Per: Decodable { let Id: Int; let Current: Bool?; let Last: Bool? }

        let Pupil: P
        let Unit: U
        let ClassDisplay: String?
        let Periods: [Per]?
    }

    static func connect(apRaw: String) async throws -> EduVulcanStoredSession {

        let ap = try EduVulcanAPParser.parse(apRaw)

        let tenantList = try ap.tokens.map { try EduVulcanJWT.tenant(of: $0) }
        let tenants = Array(Set(tenantList)).sorted()

        try? EduVulcanSessionStore.clear()
        let identity = try EduVulcanIdentity.createFresh()

        var pupils: [EduVulcanPupil] = []

        for tenant in tenants {
            let restUrl = "\(EduVulcanHebe.host(forTenant: tenant))/\(tenant)"

            guard let registerURL = URL(string: "\(restUrl)/\(EduVulcanHebe.Endpoint.registerJWT)"),
                  let pupilsURL = URL(string: "\(restUrl)/\(EduVulcanHebe.Endpoint.registerHebe)?mode=2")
            else {
                throw EduVulcanHebeError.invalidURL
            }

            let envelope: [String: Any] = [
                "OS": EduVulcanHebe.operatingSystem,
                "DeviceModel": EduVulcanHebe.deviceModel,
                "Certificate": identity.certificateBase64,
                "CertificateType": "X509",
                "CertificateThumbprint": identity.thumbprint,
                "Tokens": ap.tokens,
                "selfIdentifier": UUID().uuidString.lowercased()
            ]

            _ = try await EduVulcanHebeClient.post(
                registerURL,
                envelope: envelope,
                identity: identity
            )

            let data = try await EduVulcanHebeClient.get(pupilsURL, identity: identity)

            let dtos: [PupilDTO]
            do {
                dtos = try JSONDecoder().decode([PupilDTO].self, from: data)
            } catch {
                throw EduVulcanHebeError.decoding("lista uczniów")
            }

            for dto in dtos {
                let periods = dto.Periods ?? []
                guard let period = periods.first(where: { $0.Current == true })
                        ?? periods.first(where: { $0.Last == true })
                        ?? periods.first
                else { continue }

                pupils.append(
                    EduVulcanPupil(
                        pupilId: dto.Pupil.Id,
                        firstName: dto.Pupil.FirstName ?? "",
                        lastName: dto.Pupil.Surname ?? "",
                        className: dto.ClassDisplay ?? "",
                        unitName: dto.Unit.DisplayName ?? dto.Unit.Name ?? "",
                        unitId: dto.Unit.Id,
                        unitSymbol: dto.Unit.Symbol,
                        periodId: period.Id,
                        restUrl: restUrl
                    )
                )
            }
        }

        guard !pupils.isEmpty else { throw EduVulcanHebeError.noPupils }

        let session = EduVulcanStoredSession(
            pupils: pupils,
            tenants: tenants,
            thumbprint: identity.thumbprint,
            connectedAt: Date()
        )

        try EduVulcanSessionStore.save(
            EduVulcanLiveContext.encoder.encode(session)
        )

        return session
    }
}
