import SwiftUI
import UIKit

// MARK: - Zmiany w planie

struct ChangesView: View {

    @State private var changes: [EduVulcanChange] =
        EduVulcanCache.load([EduVulcanChange].self, key: .changes) ?? []

    private var grouped: [(day: String, items: [EduVulcanChange])] {
        Dictionary(grouping: changes, by: { $0.date })
            .map { (day: $0.key, items: $0.value) }
            .sorted { $0.day < $1.day }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.day) { group in
                    Section(EduVulcanLiveContext.displayDay(group.day)) {
                        ForEach(group.items) { change in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(change.subject)
                                    .fontWeight(.medium)

                                Text(details(for: change))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)

                                if let text = [change.reason, change.note]
                                    .compactMap({ $0 })
                                    .filter({ !$0.isEmpty })
                                    .first {
                                    Text(text)
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .overlay {
                if changes.isEmpty {
                    ContentUnavailableView(
                        "Brak zmian",
                        systemImage: "calendar.badge.checkmark",
                        description: Text("Zastępstwa i zmiany w planie na najbliższe dwa tygodnie pojawią się tutaj. Przeciągnij w dół, aby odświeżyć.")
                    )
                }
            }
            .navigationTitle("Zastępstwa")
            .refreshable {
                _ = try? await EduVulcanSync.syncAll()
                reload()
            }
            .onReceive(NotificationCenter.default.publisher(for: EduVulcanSync.didUpdate)) { _ in
                reload()
            }
        }
    }

    private func reload() {
        changes = EduVulcanCache.load([EduVulcanChange].self, key: .changes) ?? []
    }

    private func details(for change: EduVulcanChange) -> String {
        var parts: [String] = []
        if !change.start.isEmpty { parts.append("\(change.start)–\(change.end)") }
        if let room = change.room, !room.isEmpty { parts.append("sala \(room)") }
        if let teacher = change.teacher, !teacher.isEmpty { parts.append(teacher) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Oceny

struct GradesView: View {

    @State private var grades: [EduVulcanGrade] =
        EduVulcanCache.load([EduVulcanGrade].self, key: .grades) ?? []

    private var grouped: [(subject: String, items: [EduVulcanGrade])] {
        Dictionary(grouping: grades, by: { $0.subject })
            .map { (subject: $0.key, items: $0.value) }
            .sorted { $0.subject.localizedCompare($1.subject) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(grouped, id: \.subject) { group in
                    Section(group.subject) {
                        ForEach(group.items) { grade in
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(grade.column ?? "Ocena")
                                        .fontWeight(.medium)

                                    Text(caption(for: grade))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text(grade.value)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.indigo)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .overlay {
                if grades.isEmpty {
                    ContentUnavailableView(
                        "Brak ocen",
                        systemImage: "graduationcap",
                        description: Text("Połącz konto eduVULCAN w Ustawieniach, a oceny pojawią się tutaj. Przeciągnij w dół, aby odświeżyć.")
                    )
                }
            }
            .navigationTitle("Oceny")
            .refreshable {
                _ = try? await EduVulcanSync.syncAll()
                reload()
            }
            .onReceive(NotificationCenter.default.publisher(for: EduVulcanSync.didUpdate)) { _ in
                reload()
            }
        }
    }

    private func reload() {
        grades = EduVulcanCache.load([EduVulcanGrade].self, key: .grades) ?? []
    }

    private func caption(for grade: EduVulcanGrade) -> String {
        var parts: [String] = []
        if let weight = grade.weight {
            parts.append("Waga: \(weight.formatted())")
        }
        if let date = grade.date {
            parts.append(EduVulcanLiveContext.displayDay(date))
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Podgląd surowych odpowiedzi API (diagnostyka)

struct EduVulcanDebugView: View {

    @State private var responses = EduVulcanDebug.load()

    var body: some View {
        List {
            if responses.isEmpty {
                Text("Brak zapisanych odpowiedzi. Połącz konto lub zsynchronizuj dane.")
                    .foregroundStyle(.secondary)
            }

            ForEach(responses.keys.sorted(), id: \.self) { key in
                NavigationLink(key) {
                    ScrollView {
                        Text(responses[key] ?? "")
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .padding()
                    }
                    .navigationTitle("Odpowiedź")
                    .toolbar {
                        Button("Kopiuj") {
                            UIPasteboard.general.string = responses[key]
                        }
                    }
                }
                .font(.caption)
            }

            if !responses.isEmpty {
                Button("Wyczyść podgląd", role: .destructive) {
                    EduVulcanDebug.clear()
                    responses = [:]
                }
            }
        }
        .navigationTitle("Odpowiedzi API")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { responses = EduVulcanDebug.load() }
    }
}
