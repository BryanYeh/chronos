import AppKit;

/// Owns the menu bar extra and the app lifecycle hooks.
///
/// When the main window is closed the app steps out of the Dock and keeps running as a
/// menu bar extra. Choosing "Open Chronos" brings it back.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var appState: AppState?;
    
    private var menuBarController: MenuBarController?;
    private var windowObserver: NSObjectProtocol?;
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let appState = appState else {
            return;
        }
        
        menuBarController = MenuBarController(timer: appState.timer) { [weak self] in
            self?.showMainWindow();
        };
        
        windowObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            MainActor.assumeIsolated {
                self?.handleWindowClosing(note.object as? NSWindow);
            }
        };
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        menuBarController = nil;
        if let windowObserver = windowObserver {
            NotificationCenter.default.removeObserver(windowObserver);
            self.windowObserver = nil;
        }
    }
    
    /// Brings the window back and puts the app back in the Dock.
    func showMainWindow() {
        NSApp.setActivationPolicy(.regular);
        
        if let action = appState?.openMainWindowAction {
            action();
        } else {
            NotificationCenter.default.post(name: .chronosOpenMainWindow, object: nil);
        }
        
        // Activate once the window has been created.
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true);
        }
    }
    
    /// Hides the app from the Dock once its last window closes, so it keeps running as
    /// a menu bar extra instead of sitting in the Dock with no windows.
    private func handleWindowClosing(_ window: NSWindow?) {
        guard let window = window else {
            return;
        }
        
        // Only normal-level windows count — the menu bar extra's own status bar window
        // is always visible and must not keep the app in the Dock.
        let otherWindows = NSApp.windows.filter {
            $0 !== window && $0.isVisible && $0.level == .normal;
        };
        
        guard otherWindows.isEmpty else {
            return;
        }
        
        NSApp.setActivationPolicy(.accessory);
    }
}
