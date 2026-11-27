import SwiftUI
import TrainingDomain

struct WorkoutRestCards<Upcoming: View>: View {
    let remaining: TimeInterval
    let feedbackExercise: String?
    let completedSet: Int
    let heading: LocalizedStringKey?
    let adjust: (RestAdjustment) -> Void
    let answer: (Effort?) -> Void
    let correct: () -> Void
    @ViewBuilder let upcoming: () -> Upcoming

    @ScaledMetric(relativeTo: .largeTitle) private var timerSize = 76
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 8) {
                Label("Rest", systemImage: "timer")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                WorkoutRestCountdown(
                    remaining: remaining,
                    font: .system(size: timerSize, weight: .bold, design: .rounded)
                )
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                HStack(spacing: 10) {
                    Button("−0:15") { adjust(.shorten) }
                        .accessibilityLabel("Shorten rest by 15 seconds")
                    Button("+0:15") { adjust(.extend) }
                        .accessibilityLabel("Extend rest by 15 seconds")
                }
                .buttonStyle(.bordered)
                .monospacedDigit()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(Color.teal.opacity(0.12), in: .rect(cornerRadius: 24))

            if let feedbackExercise {
                feedbackPrompt(for: feedbackExercise)
                    .transition(.opacity)
            }

            VStack(alignment: .leading, spacing: 10) {
                if let heading {
                    Label(heading, systemImage: "arrow.right")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                upcoming()
            }
            .font(.subheadline)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor, in: .rect(cornerRadius: 18))

            let row =
                typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            row {
                Label("Set \(completedSet) completed", systemImage: "checkmark.circle")
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                Button("Correct set", action: correct)
            }
            .font(.subheadline)
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardColor, in: .rect(cornerRadius: 18))
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: feedbackExercise != nil)
    }

    private var cardColor: Color { Color(uiColor: .secondarySystemGroupedBackground) }

    private func feedbackPrompt(for exercise: String) -> some View {
        VStack(spacing: 8) {
            Label {
                Text("How did \(exercise) feel?").font(.headline)
            } icon: {
                Image(systemName: "bubble.left").foregroundStyle(.indigo)
            }
            Text("This card closes when you answer.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            let buttons = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 8))
            buttons {
                feedbackButton(Text("Hard"), effort: .hard)
                feedbackButton(Text(verbatim: "OK"), effort: nil)
                feedbackButton(Text("Easy"), effort: .easy)
            }
            .buttonStyle(.bordered)
            .tint(.indigo)
        }
        .multilineTextAlignment(.center)
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(cardColor, in: .rect(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18).strokeBorder(.indigo.opacity(0.35), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func feedbackButton(_ label: Text, effort: Effort?) -> some View {
        Button {
            answer(effort)
        } label: {
            label.frame(maxWidth: .infinity)
        }
    }
}
