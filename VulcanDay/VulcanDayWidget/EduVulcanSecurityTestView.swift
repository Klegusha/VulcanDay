
import SwiftUI

struct EduVulcanSecurityTestView: View {

    @State private var result = "Test nie został jeszcze uruchomiony."
    @State private var isRunning = false
    @State private var isSuccess = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {

            Text("Test bezpieczeństwa")
                .font(.largeTitle.bold())

            Text("Sprawdzimy lokalne przechowywanie danych i klucz RSA.")
                .foregroundStyle(.secondary)

            Button {
                runTest()
            } label: {
                HStack {
                    Image(systemName: "lock.shield")
                    Text("Uruchom test")
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            .buttonStyle(.borderedProminent)
            .disabled(isRunning)

            if isRunning {
                ProgressView("Testowanie...")
            }

            ScrollView {
                Text(result)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(
                        .secondary.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 12)
                    )
            }

            Spacer()
        }
        .padding()
        .navigationTitle("Diagnostyka")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func runTest() {
        isRunning = true

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let output = try EduVulcanSecurityTest.run()

                DispatchQueue.main.async {
                    result = output
                    isSuccess = true
                    isRunning = false
                }
            } catch {
                DispatchQueue.main.async {
                    result = "BŁĄD TESTU:\n\(error)"
                    isSuccess = false
                    isRunning = false
                }
            }
        }
    }
}
