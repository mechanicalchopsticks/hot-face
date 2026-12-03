import AVFAudio
import AlarmKit
import OSLog
import SwiftUI
import TrainingInterface
import TrainingRepositories
import UserNotifications

extension HoldCue {
    var title: LocalizedStringResource {
        switch self {
        case .firstHold: "First hold"
        case .holdPause: "Pause between holds"
        case .lastHold: "Last hold"
        case .lastHoldComplete: "Last hold complete · Rest"
        case .lastSetComplete: "Last set complete"
        case .restComplete: "Rest complete · Next set ready"
        }
    }

    var notificationID: String { "hold-trial." + rawValue }

    static func clearDeliveredNotifications() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: allCases.map(\.notificationID))
    }
}

private actor WorkoutCuePlayer {
    private var player: AVAudioPlayer?

    private var bridgesNextBeat = false
    private var scheduled: [Date: AVAudioPlayer] = [:]

    // Queue preparation too: the refresh at hold start cancels the sleeping task
    // just as the final preparation beat becomes due.
    func scheduleCountdowns(_ cues: [WorkoutTimingCue], delegate: HoldAudioDelegate) -> Set<Date> {
        guard !Task.isCancelled else { return [] }
        let now = Date.now
        let hadScheduledAudio = !scheduled.isEmpty
        let upcoming = cues.filter { $0.date > now }
        for (date, audio) in scheduled where date > now {
            guard
                !upcoming.contains(where: {
                    $0.date == date
                        && $0.kind.countdownSound(secondsBeforeEnd: $0.secondsBeforeEnd) == audio.url?.lastPathComponent
                })
            else { continue }
            audio.stop()
            scheduled[date] = nil
        }
        if player == nil && scheduled.isEmpty {
            guard !upcoming.isEmpty else {
                if hadScheduledAudio { deactivate() }
                return []
            }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, options: .mixWithOthers)
                try session.setActive(true)
            } catch { return [] }
        }
        for cue in upcoming where scheduled[cue.date] == nil {
            let file = cue.kind.countdownSound(secondsBeforeEnd: cue.secondsBeforeEnd)
            guard let url = Bundle.main.url(forResource: file, withExtension: nil),
                let audio = try? AVAudioPlayer(contentsOf: url)
            else { continue }
            audio.delegate = delegate
            guard audio.prepareToPlay() else { continue }
            let delay = cue.date.timeIntervalSinceNow
            guard delay > 0, audio.play(atTime: audio.deviceCurrentTime + delay) else { continue }
            scheduled[cue.date] = audio
        }
        if scheduled.isEmpty && player == nil { deactivate() }
        return Set(scheduled.keys)
    }

    func duckForScheduledBeat(_ cue: WorkoutTimingCue) -> Bool {
        guard scheduled[cue.date] != nil else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .duckOthers)
        return true
    }

    func start(_ next: AVAudioPlayer, bridgesNextBeat: Bool) -> Bool {
        let session = AVAudioSession.sharedInstance()
        do {
            if player == nil {
                try session.setCategory(.playback, options: .duckOthers)
                try session.setActive(true)
            }
            self.bridgesNextBeat = bridgesNextBeat
            player?.stop()
            player = next
            // AVAudioPlayer.play() also activates its session synchronously.
            if next.play() { return true }
        } catch {
            // The notification delegate can fall back to the system sound.
        }
        deactivate()
        return false
    }

    func release(_ finished: AVAudioPlayer) async {
        // Keep ducking across small delivery delays. A replacement player owns the
        // session immediately; a cancelled sequence releases it after this grace.
        if let date = scheduled.first(where: { $0.value === finished })?.key {
            scheduled[date] = nil
            try? await Task.sleep(for: .milliseconds(250))
            guard player == nil else { return }
            if !scheduled.keys.contains(where: { $0 <= .now }) { deactivate() }
            return
        }
        if player === finished && bridgesNextBeat {
            try? await Task.sleep(for: .milliseconds(250))
        }
        guard player === finished else { return }
        deactivate()
    }

    private func deactivate() {
        player = nil
        let session = AVAudioSession.sharedInstance()
        if scheduled.isEmpty {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        } else if !scheduled.keys.contains(where: { $0 <= .now }) {
            try? session.setCategory(.playback, options: .mixWithOthers)
        }
    }
}

final class HoldAudioDelegate: NSObject, ObservableObject, UIApplicationDelegate, UNUserNotificationCenterDelegate,
    AVAudioPlayerDelegate
{
    private let cuePlayer = WorkoutCuePlayer()
    private var playback: Task<Void, Never>?
    private var foregroundCues = ForegroundWorkoutCues()
    private let audioLog = Logger(subsystem: "HotFace", category: "WorkoutAudio")

    func schedule(_ cues: [WorkoutTimingCue]) {
        playback?.cancel()
        foregroundCues.update(cues, at: .now)
        playback = Task {
            guard !Task.isCancelled, foregroundCues.nextDate != nil else { return }
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            guard !Task.isCancelled else { return }
            let systemPlaysExpiry = settings.authorizationStatus == .authorized && settings.soundSetting == .enabled
            while let deadline = foregroundCues.nextDate {
                do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) } catch { return }
                guard !Task.isCancelled else { return }
                if let cue = foregroundCues.takeDue(at: .now) {
                    if await cuePlayer.duckForScheduledBeat(cue) { continue }
                    if cue.showsNotification && systemPlaysExpiry { continue }
                    // Once dequeued, a due fallback beat belongs to this task even during a refresh.
                    play(cue)
                }
            }
        }
    }

    private func play(_ cue: WorkoutTimingCue) {
        Task {
            if await self.play(
                soundFile: cue.kind.countdownSound(secondsBeforeEnd: cue.secondsBeforeEnd),
                bridgesNextBeat: cue.secondsBeforeEnd > 0)
            {
                self.audioLog.info("Started workout cue \(cue.kind.rawValue, privacy: .public)")
            } else {
                self.audioLog.error("Could not play workout cue \(cue.kind.rawValue, privacy: .public)")
            }
        }
    }

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        SessionActivityController.shared.scheduleWorkoutAudio = { [weak self] cues in
            guard let self else { return [] }
            self.schedule(cues)
            return await self.cuePlayer.scheduleCountdowns(cues, delegate: self)
        }
        HealthWorkoutController.shared.configure()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions
    {
        if let raw = notification.request.content.userInfo["workoutCue"] as? String,
            let kind = WorkoutTimingCue.Kind(rawValue: raw)
        {
            guard notification.request.content.sound != nil else { return [.banner] }
            let info = notification.request.content.userInfo
            let beat = info["beat"] as? Int ?? 0
            let started = await play(soundFile: kind.countdownSound(secondsBeforeEnd: beat), bridgesNextBeat: beat > 0)
            var options: UNNotificationPresentationOptions = info["visible"] as? Bool == true ? [.banner] : []
            if !started { options.insert(.sound) }
            return options
        }
        guard let cue = HoldCue(rawValue: notification.request.content.userInfo["holdCue"] as? String ?? "") else {
            return [.banner, .sound]
        }
        let started = await play(soundFile: cue.soundFile)
        return started ? [] : [.sound]
    }

    private func play(soundFile: String, bridgesNextBeat: Bool = false) async -> Bool {
        guard let url = Bundle.main.url(forResource: soundFile, withExtension: nil),
            let next = try? AVAudioPlayer(contentsOf: url)
        else { return false }
        next.delegate = self
        return await cuePlayer.start(next, bridgesNextBeat: bridgesNextBeat)
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if flag, let file = player.url?.lastPathComponent {
            audioLog.info("Finished workout audio \(file, privacy: .public)")
        }
        Task { await cuePlayer.release(player) }
    }

    func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { await cuePlayer.release(player) }
    }
}

struct HoldAudioProbe: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("holdTrial") private var savedTrial = Data()
    @AppStorage("holdTrialUsesAlarms") private var activeAlarms = false
    @AppStorage("holdTrialAlarmIDs") private var alarmIDs = Data()
    @AppStorage("holdTrialPrefersAlarms") private var useAlarms = false
    @State private var automatic = true
    @State private var pause = 3
    @State private var longHold = false
    @State private var scheduling = false
    @State private var errorMessage: String?

    private var trial: HoldTrial? { try? JSONDecoder().decode(HoldTrial.self, from: savedTrial) }
    private let center = UNUserNotificationCenter.current()

    var body: some View {
        Section("Hold audio test") {
            if let trial {
                LabeledContent("Audio method") {
                    if activeAlarms { Text("System alarms") } else { Text("Local notifications") }
                }
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let now = tick.date
                    Text("Set \(trial.set)")
                    if let last = trial.events.last(where: { $0.date <= now }) {
                        Text(last.cue.title)
                    } else {
                        Text("Get ready")
                    }
                    if let next = trial.events.first(where: { $0.date > now }) {
                        LabeledContent(next.cue.title) {
                            Text(timerInterval: now...next.date, countsDown: true, showsHours: false)
                        }
                    }
                    if let next = trial.continuation(at: now) {
                        Button {
                            if let current = trial.continuation(at: .now) { schedule(current) }
                        } label: {
                            if next.set == trial.set { Text("Start last hold") } else { Text("Start second set") }
                        }
                    }
                }
                Button("End audio test") {
                    do {
                        try clearAlerts()
                        savedTrial = Data()
                        errorMessage = nil
                    } catch { errorMessage = error.localizedDescription }
                }
            } else {
                Picker("Audio method", selection: $useAlarms) {
                    Text("Local notifications").tag(false)
                    Text("System alarms").tag(true)
                }
                Toggle("Automatically start last hold", isOn: $automatic)
                DurationPicker("Pause between holds", seconds: $pause, range: 1...10)
                Toggle("Use 1:30 holds for reboot test", isOn: $longHold)
                Button("Start audio test") {
                    scheduling = true
                    Task { @MainActor in
                        defer { scheduling = false }
                        do {
                            if useAlarms {
                                guard try await AlarmManager.shared.requestAuthorization() == .authorized else {
                                    throw ProbeError.alarmPermission
                                }
                            } else {
                                _ = try await center.requestAuthorization(options: [.alert, .sound])
                                let settings = await center.notificationSettings()
                                guard settings.authorizationStatus == .authorized, settings.soundSetting == .enabled
                                else {
                                    errorMessage = String(
                                        localized: "Allow notifications and sounds in Settings to run the audio test.")
                                    return
                                }
                            }
                            activeAlarms = useAlarms
                            let first = HoldTrial(
                                set: 1, startsAutomatically: automatic, pauseDuration: Double(pause),
                                holdDuration: longHold ? 90 : 6, now: .now)
                            try await install(first)
                        } catch { errorMessage = error.localizedDescription }
                    }
                }
            }
            if let errorMessage { Text(verbatim: errorMessage) }
        }
        .disabled(scheduling)
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { HoldCue.clearDeliveredNotifications() }
        }
    }

    private func schedule(_ next: HoldTrial) {
        scheduling = true
        Task { @MainActor in
            defer { scheduling = false }
            do { try await install(next) } catch { errorMessage = error.localizedDescription }
        }
    }

    private func install(_ trial: HoldTrial) async throws {
        let data = try JSONEncoder().encode(trial)
        try clearAlerts()
        do {
            if activeAlarms {
                let ids = trial.events.map { _ in UUID() }
                alarmIDs = try JSONEncoder().encode(ids)
                for (event, id) in zip(trial.events, ids) {
                    _ = try await WorkoutController.shared.schedule(
                        at: event.date, title: event.cue.title,
                        id: id, sound: .named(event.cue.soundFile))
                }
            } else {
                for event in trial.events {
                    try await scheduleNotification(for: event, set: trial.set)
                }
            }
            savedTrial = data
            errorMessage = nil
        } catch {
            try clearAlerts()
            throw error
        }
    }

    private func scheduleNotification(for event: HoldEvent, set: Int) async throws {
        let content = UNMutableNotificationContent()
        content.threadIdentifier = "hold-trial"
        content.title = String(localized: event.cue.title)
        content.body = String(localized: "Set \(set)")
        content.sound = UNNotificationSound(named: .init(rawValue: event.cue.soundFile))
        content.userInfo = ["holdCue": event.cue.rawValue]
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: max(0.1, event.date.timeIntervalSinceNow), repeats: false)
        try await center.add(.init(identifier: event.cue.notificationID, content: content, trigger: trigger))
    }

    private func clearAlerts() throws {
        if !alarmIDs.isEmpty {
            let ids = try JSONDecoder().decode([UUID].self, from: alarmIDs)
            try WorkoutController.shared.cancel(ids)
            alarmIDs = Data()
        }
        center.removePendingNotificationRequests(withIdentifiers: HoldCue.allCases.map(\.notificationID))
        HoldCue.clearDeliveredNotifications()
    }
}
