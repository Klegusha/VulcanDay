
import SwiftUI

struct EduVulcanDeviceInfoView: View {

    @State private var information = "Nie sprawdzono."
    @State private var error: String?

    var body: some View {
        Form {
            Section("Informacje o urządzeniu") {
                Text(information)
                    .font(.system(.body, design: .monospaced))

                Button("Sprawdź klucz RSA") {
                    checkKey()
                }
            }

            Section {
                Text("""
                Klucz prywatny pozostaje w Keychain.
                Nie eksportujemy go ani nie wysyłamy.
                """)
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Diagnostyka RSA")
        .alert("Błąd", isPresented: Binding(
            get: { error != nil },
            set: { if !$0 { error = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(error ?? "")
        }
    }

    private func checkKey() {
        do {
            information = try EduVulcanDeviceKeys.keyInformation()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
