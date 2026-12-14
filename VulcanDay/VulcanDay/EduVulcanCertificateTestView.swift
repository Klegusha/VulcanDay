
import SwiftUI

struct EduVulcanCertificateTestView: View {

    @State private var result = "Test nie został jeszcze wykonany."
    @State private var isLoading = false

    var body: some View {
        VStack(spacing: 20) {

            Image(systemName: "key.horizontal")
                .font(.system(size: 44))
                .foregroundStyle(.indigo)

            Text("Diagnostyka klucza RSA")
                .font(.title2.bold())

            Text(result)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            Button {
                testKey()
            } label: {
                Label("Sprawdź klucz", systemImage: "checkmark.shield")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isLoading)
            
            Button {
                testCertificateStore()
            } label: {
                Label(
                    "Test magazynu certyfikatu",
                    systemImage: "lock.shield"
                )
            }
            .buttonStyle(.borderedProminent)
            .disabled(isLoading)


            Spacer()
        }
        .padding()
        .navigationTitle("Diagnostyka RSA")
        .navigationBarTitleDisplayMode(.inline)
    }

   
    private func testKey() {
        isLoading = true

        defer { isLoading = false }

        do {
            let keyInfo = try EduVulcanCertificate.publicKeyInformation()
            let derInfo = try EduVulcanCertificate.validatePublicKeyDER()
            let formatInfo = try EduVulcanCertificate.publicKeyDERFormat()

            result = """
            \(keyInfo)

            \(derInfo)

            \(formatInfo)
            """
        } catch {
            result = "Błąd: \(error.localizedDescription)"
        }
    }
    
    private func testCertificateStore() {
        isLoading = true
        defer { isLoading = false }

        do {
            let firstCertificate =
                try EduVulcanCertificateStore.loadOrCreate()

            let savedCertificate =
                try EduVulcanCertificateStore.load()

            guard let savedCertificate else {
                result = "Błąd: certyfikat nie został zapisany."
                return
            }

            guard firstCertificate == savedCertificate else {
                result = "Błąd: dane certyfikatu są różne."
                return
            }

            result = """
            TEST MAGAZYNU CERTYFIKATU

            Zapis: OK
            Odczyt: OK
            Zgodność danych: OK

            Rozmiar certyfikatu:
            \(savedCertificate.count) bajtów

            Certyfikat znajduje się w Keychain.
            """
        } catch {
            result = "Błąd: \(error.localizedDescription)"
        }
    }

    

}
