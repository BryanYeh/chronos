import SwiftUI;
import SwiftData;

@main
struct ChronosApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate;
    @State private var appState: AppState;
    
    init() {
        let appState = AppState();
        _appState = State(initialValue: appState);
        appDelegate.appState = appState;
    }
    
    var body: some Scene {
        WindowGroup(id: SceneID.mainWindow) {
            Group {
                if let container = appState.container {
                    MainView()
                        .modelContainer(container)
                } else {
                    StorageUnavailableView()
                }
            }
            .environment(appState)
        }
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandMenu("Timer") {
                Button(appState.timer.isRunning ? "Stop Timer" : "Start Timer") {
                    appState.timer.toggleFromMenuBar();
                }
                .keyboardShortcut(" ", modifiers: [.command, .shift]);
                
                Button("Continue Last Entry") {
                    appState.timer.continueLastEntry();
                }
                .disabled(appState.timer.lastStoppedEntry == nil);
            }
        }
    }
}

enum SceneID {
    static let mainWindow = "main";
}

extension Notification.Name {
    static let chronosOpenMainWindow = Notification.Name("com.chronos.openMainWindow");
}
