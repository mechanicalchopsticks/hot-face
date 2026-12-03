import SwiftUI
import TrainingDomain

struct WorkoutActiveHold<AdditionalContent: View>: View {
    enum Tone { case burntOrange, faceGradient, lightCopper }
    var tone: Tone = .faceGradient
    let exercise: ExercisePrescription
    let setCount: Int
    let equipment: EquipmentDescription?
    let gymID: UUID
    let timer: WorkoutTimeline
    let date: Date
    let perform: (WorkoutAction) -> Void
    @ViewBuilder let additionalContent: () -> AdditionalContent

    @ScaledMetric(relativeTo: .largeTitle) private var timerSize = 86
    @Environment(\.locale) private var locale

    // sRGB sampled at the center of either eye in the Apple hot face emoji.
    private let copper = Color(.sRGB, red: 139 / 255, green: 55 / 255, blue: 3 / 255)
    // A red-orange shade of the face keeps the ivory timer readable.
    private let burntOrange = Color(.sRGB, red: 188 / 255, green: 66 / 255, blue: 10 / 255)
    private let ivory = Color(.sRGB, red: 1, green: 0.97, blue: 0.93)
    private var preparing: Bool { timer.phase(at: date) == .preparation }
    private var darkTone: Bool { !preparing && tone != .lightCopper }
    private var topColor: Color {
        if preparing { return Color(red: 1, green: 0.90, blue: 0.36) }
        return switch tone {
        case .burntOrange, .faceGradient: burntOrange
        case .lightCopper: copper.mix(with: .white, by: 0.88)
        }
    }
    private var bottomColor: Color {
        if preparing { return Color(red: 0.95, green: 0.67, blue: 0.12) }
        return tone == .faceGradient ? Color(.sRGB, red: 125 / 255, green: 36 / 255, blue: 25 / 255) : topColor
    }
    @ViewBuilder private var canvas: some View {
        if preparing {
            LinearGradient(colors: [topColor, bottomColor], startPoint: .top, endPoint: .bottom)
        } else if tone == .faceGradient {
            LinearGradient(
                stops: [
                    .init(color: topColor, location: 0.08), .init(color: burntOrange, location: 0.42),
                    .init(color: bottomColor, location: 0.86),
                ],
                startPoint: .top, endPoint: .bottom)
        } else {
            topColor
        }
    }
    private var ink: Color { darkTone ? ivory : Color(.sRGB, red: 0.25, green: 0.12, blue: 0.06) }
    private var accent: Color { darkTone ? ivory : copper }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                WorkoutSetHeader(
                    name: exercise.name, number: timer.setNumber, count: setCount)
                VStack(spacing: 8) {
                    if exercise.perSide { Text("Side \(timer.sideNumber) of 2").font(.subheadline) }
                    if preparing {
                        Label("Get ready", systemImage: "timer").font(.headline)
                    } else {
                        Label(
                            "Hold \(timer.holdNumber) of \(exercise.segments.count)", systemImage: "timer"
                        )
                        .font(.headline)
                    }
                    let remaining =
                        preparing
                        ? max(0, timer.exerciseStart?.timeIntervalSince(date) ?? 0)
                        : timer.remainingExerciseTime(at: date)
                    Text(
                        verbatim: Duration.seconds(ceil(remaining)).formatted(
                            .time(pattern: .minuteSecond).locale(locale))
                    )
                    .font(.system(size: timerSize, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityIdentifier(preparing ? "preparationCountdown" : "activeHoldCountdown")
                    if let holds = exercise.timedHolds, holds.indices.contains(timer.holdNumber - 1) {
                        let total =
                            preparing ? WorkoutTimeline.preparationDuration : Double(holds[timer.holdNumber - 1])
                        ProgressView(
                            value: min(remaining, total),
                            total: total
                        )
                        .tint(accent)
                        .frame(maxWidth: 184)
                        .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                VStack(alignment: .leading, spacing: 12) {
                    WorkoutSetPrescription(
                        exercise: exercise, equipment: equipment, gymID: gymID)
                }
                .font(.subheadline)
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color.white.opacity(darkTone ? 0.05 : 0.64), in: .rect(cornerRadius: 18))
                additionalContent()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                Button {
                    perform(.pause)
                } label: {
                    Label("Pause", systemImage: "pause.fill")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(accent)
                .foregroundStyle(darkTone ? copper : ivory)
                if let firstHold = exercise.timedHolds?.first,
                    timer.canCancel(firstHoldDuration: Double(firstHold), at: date)
                {
                    Button("Cancel set") { perform(.cancel) }
                        .buttonStyle(.bordered)
                        .tint(accent)
                }
                Button {
                    perform(.complete)
                } label: {
                    if exercise.perSide && timer.sideNumber == 1 {
                        Text("Finish side early")
                    } else {
                        Text("Finish set early")
                    }
                }
                .buttonStyle(.bordered)
                .tint(accent)
            }
            .padding()
            .background(bottomColor)
        }
        .background(canvas.ignoresSafeArea())
        .foregroundStyle(ink)
        .environment(\.colorScheme, darkTone ? .dark : .light)
        .toolbarBackground(topColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(darkTone ? .dark : .light, for: .navigationBar)
    }
}

#if targetEnvironment(simulator)
    private struct WorkoutHoldPreview: View {
        let tone: WorkoutActiveHold<EmptyView>.Tone
        private static let equipment = EquipmentDescription(name: "Mancuernas", kind: .dumbbell, unit: .kg)
        private static let gymID = UUID()
        private static let duration = 30
        private static let exercise: ExercisePrescription = {
            var exercise = ExercisePrescription(
                name: "Sostén de granjero", sets: 3,
                segments: Array(repeating: .seconds(duration), count: 3))
            exercise.load = .confirmed(.init(amount: 12, unit: .kg, representation: .perImplement, implementCount: 2))
            exercise.equipmentID = equipment.id
            exercise.pauseBetweenHolds = 10
            exercise.automaticallyStartsHolds = true
            return exercise
        }()

        private struct Clock: WorkoutClock { let now: Date }

        // Freeze the same instant in the second hold so the colors can be compared directly.
        private static let timer: WorkoutTimeline = {
            let initial = WorkoutTimeline(setNumber: 2)
            let first = initial.applying(
                .start, expectedRevision: initial.revision, expectedSet: initial.setNumber,
                exerciseDuration: TimeInterval(duration), restDuration: 0,
                clock: Clock(now: .init(timeIntervalSince1970: 0)))
            return first!.followingHold(in: exercise)!
        }()
        private static let date = timer.exerciseStart!.addingTimeInterval(12)
        var body: some View {
            NavigationStack {
                WorkoutActiveHold(
                    tone: tone, exercise: Self.exercise, setCount: 3, equipment: Self.equipment,
                    gymID: Self.gymID, timer: Self.timer, date: Self.date, perform: { _ in }
                ) { EmptyView() }
                .navigationTitle(Text(verbatim: "Fuerza"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") {} }
                    ToolbarItem(placement: .primaryAction) { Button("More", systemImage: "ellipsis.circle") {} }
                }
            }
            .environment(\.locale, Locale(identifier: "es"))
        }
    }

    #Preview("A · Naranja rojizo") { WorkoutHoldPreview(tone: .burntOrange) }
    #Preview("A · Degradado") { WorkoutHoldPreview(tone: .faceGradient) }
    #Preview("B · Cobre claro") { WorkoutHoldPreview(tone: .lightCopper) }
#endif
