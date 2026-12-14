
import SwiftUI

struct EduVulcanNetworkTestView: View {

    @State private var result = "Nie wykonano testu."
    @State private var isLoading = false

    var body: some View {
        VStack(spacing: 20) {

            Image(systemName: "network")
                .font(.system(size: 48))
                .foregroundStyle(.indigo)

            Text("Test połączenia HTTPS")
                .font(.title2.bold())

            Text(result)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Button {
                Task {
                    await testConnection()
                }
            } label: {
                if isLoading {
                    ProgressView()
                } else {
                    Label("Sprawdź połączenie", systemImage: "antenna.radiowaves.left.and.right")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isLoading)
        }
        .padding()
        .navigationTitle("Test sieci")
    }

    @MainActor
    private func testConnection() async {
        isLoading = true
        result = "Łączenie z portalem..."

        defer {
            isLoading = false
        }

        do {
            let status = try await EduVulcanAPIClient.shared.checkPortal()
            result = status
        } catch {
            result = "Błąd połączenia:\n\(error.localizedDescription)"
        }
    }
}
