import SwiftUI
import WebKit
import Combine

// MARK: - Kontroler przeglądarki wbudowanej

@MainActor
final class EduVulcanWebController: NSObject, ObservableObject, WKNavigationDelegate {

    let webView: WKWebView
    @Published private(set) var currentURL: URL?

    private var continuation: CheckedContinuation<String, Error>?
    private var awaitingAP = false
    private var attempt = UUID()

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.load(URLRequest(url: EduVulcanHebe.loginURL))
    }

    func fetchAPContent() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            self.awaitingAP = true
            let currentAttempt = UUID()
            self.attempt = currentAttempt
            self.webView.load(URLRequest(url: EduVulcanHebe.apURL))

            DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in
                Task { @MainActor in
                    guard let self, self.attempt == currentAttempt else { return }
                    self.finish(.failure(EduVulcanAPError.timeout))
                }
            }
        }
    }

    private func finish(_ result: Result<String, Error>) {
        guard awaitingAP, let continuation else { return }
        awaitingAP = false
        self.continuation = nil
        continuation.resume(with: result)
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        currentURL = webView.url
        guard awaitingAP,
              let url = webView.url,
              url.host?.hasSuffix("eduvulcan.pl") == true,
              url.path.hasPrefix("/api/ap")
        else { return }

        let script = """
        (function() {
            var el = document.getElementById('ap');
            if (el && el.value) { return el.value; }
            return document.documentElement.outerHTML;
        })();
        """

        webView.evaluateJavaScript(script) { [weak self] result, error in
            Task { @MainActor in
                if let text = result as? String, !text.isEmpty {
                    self?.finish(.success(text))
                } else {
                    self?.finish(.failure(error ?? EduVulcanAPError.unreadable))
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(.failure(error))
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        finish(.failure(error))
    }

    // MARK: Czyszczenie danych przeglądarki 

    static func clearWebsiteData() {
        let store = WKWebsiteDataStore.default()
        store.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
            let relevant = records.filter {
                $0.displayName.contains("vulcan")
            }
            store.removeData(
                ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                for: relevant,
                completionHandler: {}
            )
        }
    }
}

struct EduVulcanWebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

// MARK: - Ekran łączenia konta

struct EduVulcanWebConnectView: View {

    private enum Phase: Equatable {
        case login
        case connecting
        case done(String)
        case failed(String)
    }

    @StateObject private var controller = EduVulcanWebController()
    @State private var phase: Phase = .login

    var body: some View {
        VStack(spacing: 0) {
            EduVulcanWebViewRepresentable(webView: controller.webView)

            Divider()

            VStack(spacing: 10) {
                switch phase {
                case .login:
                    Text("Zaloguj się na swoje konto eduVULCAN powyżej, a potem dotknij przycisku. VulcanDay nie widzi Twojego hasła.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                case .connecting:
                    ProgressView("Łączenie z eduVULCAN…")

                case .done(let message):
                    Label(message, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)

                case .failed(let message):
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                }

                Button {
                    connect()
                } label: {
                    Text(phase == .login ? "Zalogowałem się — połącz" : "Spróbuj ponownie")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(phase == .connecting)
            }
            .padding()
        }
        .navigationTitle("Logowanie")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func connect() {
        phase = .connecting

        Task {
            do {
                let raw = try await controller.fetchAPContent()
                let session = try await EduVulcanRegistration.connect(apRaw: raw)

                let summary = (try? await EduVulcanSync.syncAll()) ?? "Połączono, ale pierwsza synchronizacja się nie udała."
                let name = session.pupils.first.map { "\($0.firstName) \($0.lastName)" } ?? ""

                phase = .done("Połączono: \(name). \(summary)")
            } catch {
                phase = .failed(error.localizedDescription)
            }
        }
    }
}
