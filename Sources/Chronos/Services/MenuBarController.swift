import AppKit;

/// Native `NSStatusItem` that mirrors the running timer into the menu bar and exposes
/// quick start / stop controls.
///
/// The status item title follows the format `▶ 01:23:45 | Task Name`.
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem;
    private let timer: TimerViewModel;
    private let onOpenMainWindow: () -> Void;
    
    private var observerToken: UUID?;
    private var toggleItem: NSMenuItem?;
    private var continueItem: NSMenuItem?;
    
    init(timer: TimerViewModel, onOpenMainWindow: @escaping () -> Void) {
        self.timer = timer;
        self.onOpenMainWindow = onOpenMainWindow;
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength);
        super.init();
        
        configureStatusItem();
        buildMenu();
        
        observerToken = timer.addObserver { [weak self] snapshot in
            self?.apply(snapshot);
        };
        apply(timer.snapshot);
    }
    
    private func configureStatusItem() {
        statusItem.length = NSStatusItem.variableLength;
        statusItem.button?.title = "";
        statusItem.button?.toolTip = "Chronos — click for quick controls";
        statusItem.behavior = [.removalAllowed];
    }
    
    /// Renders the menu bar text as a template image.
    ///
    /// `NSStatusItem.button.title` is not drawn in the menu bar on current macOS, so the
    /// label is rendered into a template image instead — that is tinted automatically for
    /// light and dark mode.
    private func makeStatusImage(text: String) -> NSImage? {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium);
        let attributed = NSAttributedString(string: text, attributes: [.font: font]);
        let size = attributed.size();
        guard size.width > 0, size.height > 0 else {
            return nil;
        }
        let image = NSImage(size: size, flipped: false) { _ in
            attributed.draw(at: .zero);
            return true;
        };
        image.isTemplate = true;
        return image;
    }
    
    private func buildMenu() {
        let menu = NSMenu();
        menu.delegate = self;
        
        let toggle = NSMenuItem(title: "Start Timer", action: #selector(toggleTimer), keyEquivalent: "");
        toggle.target = self;
        menu.addItem(toggle);
        toggleItem = toggle;
        
        let continueEntry = NSMenuItem(title: "Continue Last Entry", action: #selector(continueLastEntry), keyEquivalent: "");
        continueEntry.target = self;
        menu.addItem(continueEntry);
        continueItem = continueEntry;
        
        menu.addItem(.separator());
        
        let open = NSMenuItem(title: "Open Chronos", action: #selector(openMainWindow), keyEquivalent: "");
        open.target = self;
        menu.addItem(open);
        
        menu.addItem(.separator());
        
        let quit = NSMenuItem(title: "Quit Chronos", action: #selector(quitApp), keyEquivalent: "q");
        quit.target = self;
        menu.addItem(quit);
        
        statusItem.menu = menu;
    }
    
    /// Reflects the current timer state in the menu bar title and menu items.
    private func apply(_ snapshot: TimerViewModel.TimerSnapshot) {
        // Stopping resets the item, the same way the main panel resets.
        if snapshot.isRunning {
            var title = "▶ \(DurationFormatter.clock(snapshot.elapsedSeconds))";
            if !snapshot.taskDescription.isEmpty {
                title += " | \(snapshot.taskDescription)";
            }
            statusItem.button?.image = makeStatusImage(text: title);
        } else {
            statusItem.button?.image = makeStatusImage(text: "▶ 00:00:00");
        }
        
        toggleItem?.title = snapshot.isRunning ? "Stop Timer" : "Start Timer";
        continueItem?.isEnabled = snapshot.canContinue && !snapshot.isRunning;
    }
    
    @objc private func toggleTimer() {
        timer.toggleFromMenuBar();
    }
    
    @objc private func continueLastEntry() {
        timer.continueLastEntry();
    }
    
    @objc private func openMainWindow() {
        onOpenMainWindow();
    }
    @objc private func quitApp() {
        NSApp.terminate(nil);
    }
}
