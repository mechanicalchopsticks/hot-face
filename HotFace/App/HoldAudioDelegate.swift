import AVFAudio
import OSLog
import SwiftUI
import TrainingAdapters
import TrainingApplication
import UserNotifications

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
    let activity = SessionActivityController.shared
    private let healthSession = HealthWorkoutController()
    private(set) lazy var health = HealthWorkoutLifecycle(session: healthSession) {
        [load = TrainingDependencies.live().workouts.load] in
        try load()?.id
    }
    private let cuePlayer = WorkoutCuePlayer()
    private let foreground = ForegroundCueScheduler(clock: SystemWorkoutClock()) {
        try await Task.sleep(for: .seconds($0))
    }
    private let audioLog = Logger(subsystem: "HotFace", category: "WorkoutAudio")

    func schedule(_ cues: [WorkoutTimingCue]) {
        foreground.schedule(
            cues,
            systemPlaysExpiry: {
                let settings = await UNUserNotificationCenter.current().notificationSettings()
                return settings.authorizationStatus == .authorized && settings.soundSetting == .enabled
            }, duckScheduled: { [cuePlayer] in await cuePlayer.duckForScheduledBeat($0) },
            play: { [weak self] in self?.play($0) })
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
        activity.scheduleWorkoutAudio = { [weak self] cues in
            guard let self else { return [] }
            self.schedule(cues)
            return await self.cuePlayer.scheduleCountdowns(cues, delegate: self)
        }
        activity.didPublishOpenWorkout = health.reconcile
        healthSession.configure(health)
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
