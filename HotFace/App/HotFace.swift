import SwiftUI

@main
struct HotFace: App {
    private let dependencies = TrainingDependencies.live()
    @UIApplicationDelegateAdaptor(HoldAudioDelegate.self) private var audioDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.arguments.contains("-workout-probe") {
                WorkoutProbeView()
            } else {
                TrainingTabView(dependencies: dependencies)
                    .environment(audioDelegate.health)
                    .environment(audioDelegate.activity)
                    .onChange(of: scenePhase, initial: true) {
                        if scenePhase == .active {
                            audioDelegate.activity.refresh()
                        }
                    }
                    .task {
                        // A catalog update failure must leave offline training available. Settings retries it.
                        try? dependencies.gymCatalog.updateLinkedGyms()
                        await StorageTrialRunner.runIfRequested()
                    }
            }
        }
    }
}
