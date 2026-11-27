#if targetEnvironment(simulator)
    import SwiftUI
    import TrainingDomain
    import TrainingInterface

    struct WorkoutRestPreview: View {
        enum Layout { case timer, exercise }
        let layout: Layout

        @State private var remaining: TimeInterval = 75
        @State private var awaitingFeedback = true
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @Environment(\.dynamicTypeSize) private var typeSize
        private static let equipment = EquipmentDescription(name: "Barra", kind: .barbell, unit: .kg)
        private static let gymID = UUID()
        private static let next: ExercisePrescription = {
            var exercise = ExercisePrescription(name: "Peso muerto rumano", sets: 3, segments: [.repetitions(10)])
            exercise.equipmentID = equipment.id
            exercise.station = "Rack 2"
            exercise.instructions = "Acercá la barra al cuerpo."
            exercise.load = .confirmed(
                .init(amount: 40, unit: .kg, representation: .includingEquipment, implementCount: 1))
            return exercise
        }()

        var body: some View {
            NavigationStack {
                ScrollView {
                    Group {
                        if layout == .timer {
                            WorkoutRestCards(
                                remaining: remaining, feedbackExercise: awaitingFeedback ? "Sentadilla" : nil,
                                completedSet: 3, heading: "Next exercise",
                                adjust: { adjustment in
                                    let now = Date.now
                                    remaining = adjustment.applying(to: now.addingTimeInterval(remaining), at: now)
                                        .timeIntervalSince(now)
                                },
                                answer: { _ in awaitingFeedback = false }, correct: {}
                            ) {
                                nextSetContent
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 10) {
                                ViewThatFits(in: .horizontal) {
                                    HStack {
                                        compactTimer
                                        Spacer(minLength: 12)
                                        adjustmentButtons
                                    }
                                    VStack(alignment: .leading, spacing: 10) {
                                        compactTimer
                                        adjustmentButtons
                                    }
                                }
                                .padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(cardColor, in: .rect(cornerRadius: 18))
                                nextExercise
                                completedSet
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                }
                .background(Color(uiColor: .systemGroupedBackground))
                .navigationTitle(Text(verbatim: "Tren inferior"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") {} }
                    ToolbarItem(placement: .primaryAction) { Button("More", systemImage: "ellipsis.circle") {} }
                }
                .safeAreaInset(edge: .bottom) {
                    Button {
                    } label: {
                        Text("End rest").frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding()
                    .background(.bar)
                }
            }
            .environment(\.locale, Locale(identifier: "es"))
        }

        private var cardColor: Color { Color(uiColor: .secondarySystemGroupedBackground) }

        private var restLabel: some View {
            Label("Rest", systemImage: "timer").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
        }

        private var compactTimer: some View {
            VStack(alignment: .leading, spacing: 2) {
                restLabel
                WorkoutRestCountdown(remaining: remaining, font: .title.bold())
            }
        }

        private var adjustmentButtons: some View {
            HStack(spacing: 10) {
                Button("−0:15") { remaining = max(0, remaining - 15) }
                    .accessibilityLabel("Shorten rest by 15 seconds")
                Button("+0:15") { remaining += 15 }
                    .accessibilityLabel("Extend rest by 15 seconds")
            }
            .buttonStyle(.bordered)
            .monospacedDigit()
        }

        private var nextExercise: some View {
            VStack(alignment: .leading, spacing: 10) {
                Label("Next exercise", systemImage: "arrow.right")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                nextSetContent
            }
            .padding(20)
            .background(cardColor, in: .rect(cornerRadius: 18))
        }

        @ViewBuilder
        private var nextSetContent: some View {
            WorkoutSetHeader(name: Self.next.name, number: 1, count: 3)
            Divider()
            WorkoutSetPrescription(exercise: Self.next, equipment: Self.equipment, gymID: Self.gymID, showsIcons: true)
                .font(.subheadline)
        }

        private var feedbackQuestion: some View {
            Text("How did \("Sentadilla") feel?").font(.headline)
        }

        private var feedbackButtons: some View {
            let buttonsLayout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 8))
            return buttonsLayout {
                Button("Hard", action: finishFeedback)
                Button(action: finishFeedback) { Text(verbatim: "OK") }
                Button("Easy", action: finishFeedback)
            }
            .buttonStyle(.bordered)
        }

        private func finishFeedback() {
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
                awaitingFeedback = false
            }
        }

        private var completedSet: some View {
            VStack(alignment: .leading, spacing: 10) {
                let rowLayout =
                    typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                rowLayout {
                    Label("Set \(3) completed", systemImage: "checkmark.circle")
                    Spacer(minLength: 0)
                    Button("Correct set") {}
                }
                .font(.subheadline)
                if awaitingFeedback {
                    Divider()
                    feedbackQuestion
                    feedbackButtons
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(cardColor, in: .rect(cornerRadius: 18))
        }
    }

    #Preview("A · Tiempo") { WorkoutRestPreview(layout: .timer) }
    #Preview("B · Ejercicio") { WorkoutRestPreview(layout: .exercise) }
#endif
