
import SwiftUI
import UIKit

struct EduVulcanLoginView: View {

    var body: some View {
        VStack(spacing: 24) {

            Image(systemName: "person.crop.rectangle")
                .font(.system(size: 56))
                .foregroundStyle(.indigo)

            Text("Połącz z eduVULCAN")
                .font(.title2.bold())

            Text("""
            Otwórz oficjalny portal eduVULCAN,
            aby zalogować się na swoje konto.
            VulcanDay nie przechwytuje hasła
            ani danych logowania.
            """)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)

            Button(action: openEduVulcan) {
                Label(
                    "Otwórz eduVULCAN",
                    systemImage: "arrow.up.right.square"
                )
                .frame(maxWidth: .infinity)
                .padding()
            }
            .buttonStyle(.borderedProminent)

            Spacer()
        }
        .padding()
        .navigationTitle("Logowanie")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func openEduVulcan() {
        guard let url = URL(string: "https://eduvulcan.pl") else {
            return
        }

        UIApplication.shared.open(url)
    }
}
