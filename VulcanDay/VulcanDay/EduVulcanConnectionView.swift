
import SwiftUI

struct EduVulcanConnectionView: View {

    @AppStorage(EduVulcanHebe.hostOverrideKey) private var hostOverride = ""

    @State private var isSessionStored = false
    @State private var session: EduVulcanStoredSession?
    @State private var isSyncing = false
    @State private var message: String?
    @State private var errorMessage: String?
    @State private var showError = false

    var body: some View {
        Form {

            Section("Status połączenia") {

                HStack(spacing: 12) {
                    Image(
                        systemName: isSessionStored
                            ? "checkmark.circle.fill"
                            : "xmark.circle.fill"
                    )
                    .font(.title2)
                    .foregroundStyle(isSessionStored ? .green : .secondary)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(isSessionStored ? "Urządzenie zarejestrowane" : "Brak połączenia")
                            .font(.headline)

                        if let pupil = session?.pupils.first {
                            Text("\(pupil.firstName) \(pupil.lastName) · \(pupil.className)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let last = EduVulcanSync.lastSuccess {
                    LabeledContent("Ostatnia synchronizacja") {
                        Text(last, format: .dateTime.day().month().hour().minute())
                    }
                }

                if let error = EduVulcanSync.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Konto eduVULCAN") {

                NavigationLink {
                    EduVulcanWebConnectView()
                } label: {
                    Label(
                        isSessionStored ? "Połącz ponownie" : "Zaloguj i połącz",
                        systemImage: "person.crop.rectangle"
                    )
                }

                Button {
                    syncNow()
                } label: {
                    if isSyncing {
                        ProgressView()
                    } else {
                        Label("Synchronizuj teraz", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
                .disabled(!isSessionStored || isSyncing)

                Button(role: .destructive) {
                    disconnect()
                } label: {
                    Label("Rozłącz i usuń dane", systemImage: "trash")
                }
                .disabled(!isSessionStored)
            }

            Section("Zaawansowane") {
                TextField(
                    "Host API (puste = domyślny)",
                    text: $hostOverride
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)

                Text("Zmień tylko wtedy, gdy rejestracja kończy się błędem 404. Wpisz pełny adres, np. https://lekcjaplus.vulcan.net.pl. Zmiana działa przy następnym łączeniu konta.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Połączenie")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { refreshStatus() }
        .alert("Wystąpił błąd", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "Nieznany błąd.")
        }
    }

    private func refreshStatus() {
        do {
            isSessionStored = try EduVulcanConnectionManager.status() == .sessionStored
            session = try? EduVulcanLiveContext.loadSession()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    private func syncNow() {
        isSyncing = true
        message = nil

        Task {
            do {
                message = try await EduVulcanSync.syncAll()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isSyncing = false
        }
    }

    private func disconnect() {
        do {
            try EduVulcanConnectionManager.disconnect()
            try? EduVulcanCertificateStore.delete()
            EduVulcanSync.clearAll()
            EduVulcanWebController.clearWebsiteData()
            message = nil
            refreshStatus()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }
}
