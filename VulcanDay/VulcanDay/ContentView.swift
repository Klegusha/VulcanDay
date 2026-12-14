import SwiftUI

struct ContentView: View {

    @State private var refreshID = UUID()

    var body: some View {
        TabView {
            HomeView()
                .id(refreshID)
                .tabItem {
                    Label("Start", systemImage: "house.fill")
                }

            ScheduleView()
                .id(refreshID)
                .tabItem {
                    Label("Plan", systemImage: "calendar")
                }

            ChangesView()
                .id(refreshID)
                .tabItem {
                    Label("Zmiany", systemImage: "arrow.left.arrow.right")
                }

            GradesView()
                .id(refreshID)
                .tabItem {
                    Label("Oceny", systemImage: "graduationcap")
                }

            SettingsView()
                .tabItem {
                    Label("Ustawienia", systemImage: "gearshape")
                }
        }
        .tint(.indigo)
        .onReceive(
            NotificationCenter.default.publisher(for: EduVulcanSync.didUpdate)
        ) { _ in
            refreshID = UUID()
        }
    }
}

// MARK: - Models

struct Grade: Identifiable {
    let id = UUID()
    let subject: String
    let value: String
    let weight: Int
}

// MARK: - Home

struct HomeView: View {

    @State private var lessons = SharedLessons.load()

    private var todayLessons: [Lesson] {
        lessons.filter {
            $0.day == LessonTiming.todayName()
        }
    }

    private var footerText: String {
        if let last = EduVulcanSync.lastSuccess {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "pl_PL")
            formatter.dateFormat = "d MMM, HH:mm"
            return "Dane z eduVULCAN · synchronizacja: \(formatter.string(from: last))"
        }
        return "Połącz konto eduVULCAN w Ustawieniach, aby zobaczyć swój plan."
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {

                    // Header
                    VStack(alignment: .leading, spacing: 6) {
                        Text("VULCANDAY")
                            .font(.caption)
                            .fontWeight(.bold)
                            .tracking(2)
                            .foregroundStyle(.indigo)

                        Text("Cześć! 👋")
                            .font(.system(size: 32, weight: .bold, design: .rounded))

                        Text("Twój dzień szkolny w jednym miejscu.")
                            .foregroundStyle(.secondary)
                    }

                    // Current / Next lesson
                    LessonStatusView()

                    // Today's schedule
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Dzisiejszy plan")
                                .font(.title2)
                                .fontWeight(.bold)

                            Spacer()

                            Text("\(todayLessons.count) lekcji")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        ForEach(todayLessons) { lesson in
                            LessonRow(lesson: lesson)
                        }
                    }

                    // Information
                    HStack(spacing: 12) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.indigo)

                        Text(footerText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
                .padding()
            }
            .navigationBarHidden(true)
            .onAppear {
                lessons = SharedLessons.load()
            }
            .onReceive(
                NotificationCenter.default.publisher(for: EduVulcanSync.didUpdate)
            ) { _ in
                lessons = SharedLessons.load()
            }
        }
    }
}

// MARK: - Lesson Row

struct LessonRow: View {
    let lesson: Lesson

    var body: some View {
        HStack(spacing: 14) {
            Text(lesson.time.components(separatedBy: " – ").first ?? "")
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.semibold)
                .foregroundStyle(.indigo)
                .frame(width: 55, alignment: .leading)

            RoundedRectangle(cornerRadius: 3)
                .fill(.indigo.opacity(0.6))
                .frame(width: 4, height: 42)

            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.name)
                    .fontWeight(.semibold)

                Text("Sala \(lesson.room) · \(lesson.teacher)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Schedule



struct ScheduleView: View {

    @State private var lessons = SharedLessons.load()

    private let days = [
        "Poniedziałek",
        "Wtorek",
        "Środa",
        "Czwartek",
        "Piątek"
    ]

    @State private var selectedDay = ScheduleView.todayName

    private static var todayName: String {
        let weekday = Calendar.current.component(.weekday, from: Date())

        switch weekday {
        case 2: return "Poniedziałek"
        case 3: return "Wtorek"
        case 4: return "Środa"
        case 5: return "Czwartek"
        case 6: return "Piątek"
        default: return "Poniedziałek"
        }
    }

    private var selectedLessons: [Lesson] {
        lessons.filter { $0.day == selectedDay }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Dzień tygodnia", selection: $selectedDay) {
                        ForEach(days, id: \.self) { day in
                            Text(day).tag(day)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section(selectedDay) {
                    if selectedLessons.isEmpty {
                        ContentUnavailableView(
                            "Brak lekcji",
                            systemImage: "calendar",
                            description: Text("Nie masz zaplanowanych lekcji na ten dzień.")
                        )
                    } else {
                        ForEach(selectedLessons) { lesson in
                            LessonRow(lesson: lesson)
                        }
                    }
                }

                Section {
                    Label(
                        "\(selectedLessons.count) lekcji",
                        systemImage: "book.closed"
                    )
                }
            }
            .navigationTitle("Plan lekcji")
            .onAppear {
                lessons = SharedLessons.load()
            }
            .onReceive(
                NotificationCenter.default.publisher(for: EduVulcanSync.didUpdate)
            ) { _ in
                lessons = SharedLessons.load()
            }
        }
    }
}


// MARK: - Changes

// MARK: - Settings

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                
            
                NavigationLink {
                    EduVulcanConnectionView()
                } label: {
                    Label(
                        "Połączenie z eduVULCAN",
                        systemImage: "person.crop.rectangle"
                    )
                }

                Section("Deweloperskie") {
                    NavigationLink {
                        EduVulcanSecurityTestView()
                    } label: {
                        Label(
                            "Test bezpieczeństwa",
                            systemImage: "lock.shield"
                        )
                    }
                    NavigationLink {
                        EduVulcanCertificateTestView()
                    } label: {
                        Label("Diagnostyka RSA", systemImage: "key.horizontal")
                    }
                    NavigationLink {
                        EduVulcanDebugView()
                    } label: {
                        Label("Podgląd odpowiedzi API", systemImage: "doc.text.magnifyingglass")
                    }
                }
                Section("Konto") {
                    Label("Połączenie z EduVULCAN", systemImage: "person.crop.circle")
                    Label("Synchronizacja", systemImage: "arrow.triangle.2.circlepath")
                }

                Section("Wygląd") {
                    Label("Motyw systemowy", systemImage: "circle.lefthalf.filled")
                }

                Section("Informacje") {
                    HStack {
                        Text("Wersja aplikacji")
                        Spacer()
                        Text("0.1.0")
                            .foregroundStyle(.secondary)
                    }

                    Text("VulcanDay")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Ustawienia")
        }
    }
}

#Preview {
    ContentView()
}
