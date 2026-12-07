import Foundation;
import AppKit;

enum StorageError: LocalizedError {
    case directoryUnavailable;
    case moveFailed(String);
    
    var errorDescription: String? {
        switch self {
        case .directoryUnavailable:
            return "The selected folder could not be used.";
        case .moveFailed(let reason):
            return "The database could not be moved: \(reason)";
        }
    }
}

final class StorageManager {
    static let shared = StorageManager();
    
    static let customStoragePathKey = "customStoragePath";
    static let pendingMigrationKey = "pendingStoreMigration";
    static let storeFileName = "Chronos.store";
    
    private let fileManager = FileManager.default;
    private let userDefaults = UserDefaults.standard;
    
    /// The absolute URL of the SQLite store. Honours the user-selected custom directory
    /// when one has been configured, otherwise falls back to Application Support.
    var storeURL: URL {
        let customPath = userDefaults.string(forKey: StorageManager.customStoragePathKey);
        if let customPath = customPath, !customPath.isEmpty, let url = URL(string: customPath) {
            return url.appendingPathComponent(StorageManager.storeFileName);
        }
        let defaultDir = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!;
        return defaultDir.appendingPathComponent(StorageManager.storeFileName);
    }
    
    /// The directory that currently contains the store.
    var storeDirectoryURL: URL {
        return storeURL.deletingLastPathComponent();
    }
    
    /// The user-selected directory, or nil when the default location is in use.
    var customDirectoryURL: URL? {
        let customPath = userDefaults.string(forKey: StorageManager.customStoragePathKey);
        guard let customPath = customPath, !customPath.isEmpty, let url = URL(string: customPath) else {
            return nil;
        }
        return url;
    }
    
    var isUsingCustomLocation: Bool {
        return customDirectoryURL != nil;
    }
    
    /// Creates the directory that will hold the store if it does not exist yet.
    @discardableResult
    func ensureStoreDirectoryExists() -> Bool {
        let directory = storeDirectoryURL;
        if fileManager.fileExists(atPath: directory.path) {
            return true;
        }
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true);
            return true;
        } catch {
            return false;
        }
    }
    
    /// Presents a folder picker and returns the chosen directory, or `nil` if the user cancels.
    func chooseDirectory() -> URL? {
        let panel = NSOpenPanel();
        panel.canChooseDirectories = true;
        panel.canChooseFiles = false;
        panel.allowsMultipleSelection = false;
        panel.canCreateDirectories = true;
        panel.prompt = "Use Folder";
        panel.message = "Choose where Chronos should store its database.";
        
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil;
        }
        return url;
    }
    
    /// Records the folder the database should be moved to.
    ///
    /// The move itself is deferred to the next launch: SQLite keeps the store file open
    /// for as long as the process lives, and a file cannot be relocated safely while it
    /// is still open.
    func stageMigration(to directory: URL) {
        userDefaults.set(directory.absoluteString, forKey: StorageManager.pendingMigrationKey);
    }
    
    var hasPendingMigration: Bool {
        return userDefaults.string(forKey: StorageManager.pendingMigrationKey) != nil;
    }
    
    /// Performs a staged migration. Must run before the store is opened, when no
    /// connection to the database exists.
    @discardableResult
    func applyPendingMigrationIfNeeded() -> Bool {
        guard let pending = userDefaults.string(forKey: StorageManager.pendingMigrationKey),
              let directory = URL(string: pending) else {
            return false;
        }
        
        let source = storeURL;
        let destination = directory.appendingPathComponent(StorageManager.storeFileName);
        
        do {
            try migrateStoreFiles(from: source, to: destination);
        } catch {
            // The staged migration is dropped; the database stays where it was.
            userDefaults.removeObject(forKey: StorageManager.pendingMigrationKey);
            return false;
        }
        
        userDefaults.removeObject(forKey: StorageManager.pendingMigrationKey);
        
        if isDefaultDirectory(directory) {
            userDefaults.removeObject(forKey: StorageManager.customStoragePathKey);
        } else {
            userDefaults.set(directory.absoluteString, forKey: StorageManager.customStoragePathKey);
        }
        
        return true;
    }
    
    /// The default Application Support folder the database lives in when no custom
    /// location has been chosen.
    var defaultDirectory: URL {
        return fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!;
    }
    
    private func isDefaultDirectory(_ directory: URL) -> Bool {
        return directory.standardizedFileURL.path == defaultDirectory.standardizedFileURL.path;
    }
    
    /// Moves the database into `directory`.
    func migrate(to directory: URL) throws {
        try migrateStoreFiles(from: storeURL, to: directory.appendingPathComponent(StorageManager.storeFileName));
    }
    
    /// Remembers `directory` as the location to open on the next launch.
    func commitCustomDirectory(_ directory: URL) {
        userDefaults.set(directory.absoluteString, forKey: StorageManager.customStoragePathKey);
    }
    
    /// Moves the database back to Application Support and forgets the custom location.
    func resetToDefaultLocation() throws {
        try migrateStoreFiles(from: storeURL, to: defaultDirectory.appendingPathComponent(StorageManager.storeFileName));
        userDefaults.removeObject(forKey: StorageManager.customStoragePathKey);
    }
    
    /// Moves the store — and any SQLite sidecar files (`-wal`, `-shm`) — into the new directory.
    ///
    /// SwiftData also creates a sidecar *directory* named after the store without its
    /// extension (`Chronos` for `Chronos.store`), which must travel with the database.
    func migrateStoreFiles(from oldURL: URL, to newURL: URL) throws {
        let fileManager = self.fileManager;
        let newDirectory = newURL.deletingLastPathComponent();
        
        try fileManager.createDirectory(at: newDirectory, withIntermediateDirectories: true);
        
        let sourceDirectory = oldURL.deletingLastPathComponent();
        let fileName = oldURL.lastPathComponent;
        var candidates: [URL] = [];
        
        if fileManager.fileExists(atPath: oldURL.path) {
            candidates = try fileManager.contentsOfDirectory(at: sourceDirectory, includingPropertiesForKeys: nil)
                .filter { $0.lastPathComponent == fileName || $0.lastPathComponent.hasPrefix(fileName + "-") };
        }
        
        let supportDirectory = sourceDirectory.appendingPathComponent(oldURL.deletingPathExtension().lastPathComponent);
        if fileManager.fileExists(atPath: supportDirectory.path) {
            candidates.append(supportDirectory);
        }
        
        for candidate in candidates {
            let destination = newDirectory.appendingPathComponent(candidate.lastPathComponent);
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination);
            }
            try fileManager.moveItem(at: candidate, to: destination);
        }
        
        // Remove an empty support directory left behind at the old location.
        let leftover = sourceDirectory.appendingPathComponent(oldURL.deletingPathExtension().lastPathComponent);
        if fileManager.fileExists(atPath: leftover.path),
           let contents = try? fileManager.contentsOfDirectory(atPath: leftover.path),
           contents.isEmpty {
            try? fileManager.removeItem(at: leftover);
        }
    }
}
