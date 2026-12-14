import SwiftUI

@main
struct ZnikajkiApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    init() {
        _model = State(initialValue: Self.makeModel())
    }

    /// Composition root. In Debug, `-uiTesting` switches to a test-only store that is wiped at launch
    /// and to deterministic rounds, so UI tests never touch the user's progress. Release ignores it.
    private static func makeModel() -> AppModel {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uiTesting") {
            let directory = URL.temporaryDirectory.appending(path: "UITest-Progress", directoryHint: .isDirectory)
            // `-uiTestingKeepData` keeps the test store for the second launch of a relaunch test.
            if !arguments.contains("-uiTestingKeepData") {
                try? FileManager.default.removeItem(at: directory)
            }
            // UI tests run silently.
            return AppModel(store: ProgressStore(directory: directory), roundSeed: 42, sounds: SilentSoundOutput())
        }
        #endif
        // If Application Support is unavailable (practically never), fall back to the temporary
        // directory so the app still launches; nothing is overwritten either way.
        let directory = (try? ProgressStore.defaultDirectory())
            ?? FileManager.default.temporaryDirectory.appending(path: "Progress", directoryHint: .isDirectory)
        return AppModel(store: ProgressStore(directory: directory))
    }

    var body: some Scene {
        WindowGroup {
            rootView
                .environment(model)
                .environment(\.playSound, PlaySoundAction { [model] effect in model.play(effect) })
                .preferredColorScheme(.light)
                .task {
                    await model.start()
                    // After Home's start animation (≤ 1.5 s), so loading sounds never competes with it.
                    try? await Task.sleep(for: .seconds(1.6))
                    model.prepareSounds()
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { Task { await model.saveIfNeeded() } }
        }
    }

    @ViewBuilder private var rootView: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-assetGallery") {
            AssetGalleryView()
        } else {
            RootView()
        }
        #else
        RootView()
        #endif
    }
}
