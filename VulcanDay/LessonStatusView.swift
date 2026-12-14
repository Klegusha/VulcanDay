
import SwiftUI

struct LessonStatusView: View {

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in

            let result = LessonTiming.currentOrNextLesson(
                from: SharedLessons.load(),
                now: context.date
            )

            VStack(alignment: .leading, spacing: 12) {

                HStack {
                    Image(systemName: "clock")
                        .foregroundStyle(.indigo)

                    Text("Twój plan na teraz")
                        .font(.headline)

                    Spacer()

                    Text(result?.isOngoing == true ? "TRWA" : "NASTĘPNA")
                        .font(.caption2)
                        .fontWeight(.bold)
                        .foregroundStyle(.indigo)
                }

                if let result = result {

                    Text(result.lesson.name)
                        .font(.title2)
                        .fontWeight(.bold)

                    HStack {
                        Label(
                            "Sala \(result.lesson.room)",
                            systemImage: "door.left.hand.open"
                        )

                        Spacer()

                        Text(result.lesson.time)
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                    Divider()

                    HStack {
                        if result.isOngoing {
                            Text("Koniec lekcji za")
                        } else {
                            Text("Do rozpoczęcia")
                        }
                        if result.isOngoing {
                            ProgressView(value: result.progress)
                                .tint(.indigo)

                            Text("\(Int(result.progress * 100))% lekcji za Tobą")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Text("\(result.minutes) min")
                            .fontWeight(.bold)
                            .foregroundStyle(.indigo)
                    }
                    .font(.subheadline)

                    Text(result.lesson.teacher)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                } else {

                    Text("Na dziś koniec lekcji!")
                        .font(.title3)
                        .fontWeight(.semibold)

                    Text("Nie masz już zaplanowanych zajęć.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}
