import Foundation;
import SwiftData;
import Observation;
import AppKit;

/// Owns the SwiftData stack for the lifetime of the app.
///
/// The container is rebuilt whenever the storage location changes so that the
/// `ModelContainer` always points at the file the user selected.
@MainActor
@Observable
final class AppState {
    let storageManager: StorageManager;
    let timer: TimerViewModel;
    let profile: UserProfile;
    /// Tags the user has retired from the suggestions.
    let tags: TagStore;
    
    private(set) var container: ModelContainer?;
    private(set) var storageErrorMessage: String?;
    private(set) var storageStatusMessage: String?;
    
    /// Set by the main view so the menu bar extra can reopen the window after it has
    /// been closed (the view that would otherwise react to the request is gone by then).
    var openMainWindowAction: (() -> Void)?;
    
    init(storageManager: StorageManager = .shared) {
        self.storageManager = storageManager;
        self.timer = TimerViewModel();
        self.profile = UserProfile();
        self.tags = TagStore();
        
        // A staged migration is applied before anything opens the store, while no
        // connection to the database exists yet.
        storageManager.applyPendingMigrationIfNeeded();
        
        self.loadContainer();
    }
    
    var storeURL: URL {
        return storageManager.storeURL;
    }
    
    var isUsingCustomLocation: Bool {
        return storageManager.isUsingCustomLocation;
    }
    
    /// Builds a container bound to a specific store file.
    static func makeContainer(at url: URL) throws -> ModelContainer {
        let directory = url.deletingLastPathComponent();
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true);
        let configuration = ModelConfiguration(
            "Chronos",
            schema: nil,
            url: url,
            allowsSave: true,
            cloudKitDatabase: .none
        );
        return try ModelContainer(
            for: Client.self,
            Project.self,
            TimeEntry.self,
            Invoice.self,
            TaskFavorite.self,
            configurations: configuration
        );
    }
    
    /// (Re)creates the container and re-attaches the timer view model to it.
    func loadContainer() {
        do {
            storageManager.ensureStoreDirectoryExists();
            let container = try AppState.makeContainer(at: storageManager.storeURL);
            self.container = container;
            self.storageErrorMessage = nil;
            timer.attach(context: container.mainContext);
            timer.restoreState();
        } catch {
            self.container = nil;
            self.storageErrorMessage = error.localizedDescription;
        }
    }
    
    /// Asks for a folder and moves the database there.
    ///
    /// SQLite holds the store file open for as long as the process lives, so the move
    /// is staged and performed at the next launch — Chronos restarts itself for this.
    func changeStorageLocation() {
        guard let directory = storageManager.chooseDirectory() else {
            return;
        }
        storageManager.stageMigration(to: directory);
        storageStatusMessage = "Moving the database to \(directory.path) — restarting Chronos…";
        restartApplication();
    }
    
    /// Moves the database back to Application Support.
    func resetStorageLocation() {
        guard storageManager.isUsingCustomLocation else {
            return;
        }
        storageManager.stageMigration(to: storageManager.defaultDirectory);
        storageStatusMessage = "Moving the database back to the default location — restarting Chronos…";
        restartApplication();
    }
    
    /// Quits and relaunches Chronos. The staged migration is applied on the way up.
    private func restartApplication() {
        let bundlePath = Bundle.main.bundleURL.path;
        
        let helper = Process();
        helper.executableURL = URL(fileURLWithPath: "/bin/sh");
        helper.arguments = ["-c", "sleep 1; open \"\(bundlePath)\""];
        helper.standardOutput = FileHandle.nullDevice;
        helper.standardError = FileHandle.nullDevice;
        try? helper.run();
        
        NSApp.terminate(nil);
    }
    
    /// Closes the store so the file can be moved safely.
    private func releaseStore() {
        timer.detach();
        container = nil;
    }
    
    /// Deletes every record and starts again with an empty database.
    ///
    /// The store file itself stays where it is — only the data is cleared.
    func resetDatabase() {
        guard let context = container?.mainContext else {
            return;
        }
        
        do {
            try context.delete(model: Invoice.self);
            try context.delete(model: TimeEntry.self);
            try context.delete(model: TaskFavorite.self);
            try context.delete(model: Project.self);
            try context.delete(model: Client.self);
            try context.save();
            timer.reset();
            storageStatusMessage = "Database reset — everything has been deleted.";
            storageErrorMessage = nil;
        } catch {
            storageErrorMessage = error.localizedDescription;
        }
    }
}
