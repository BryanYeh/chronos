import XCTest;
import SwiftData;
@testable import Chronos;

final class StorageMigrationTests: XCTestCase {
    private var root: URL!
    
    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("chronos-storage-tests-\(UUID().uuidString)");
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true);
    }
    
    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root);
    }
    
    /// Creates a fake store with the files SwiftData actually produces.
    private func makeStore(in directory: URL) throws -> URL {
        let store = directory.appendingPathComponent("Chronos.store");
        try Data("sqlite".utf8).write(to: store);
        try Data("wal".utf8).write(to: directory.appendingPathComponent("Chronos.store-wal"));
        try Data("shm".utf8).write(to: directory.appendingPathComponent("Chronos.store-shm"));
        
        let sidecar = directory.appendingPathComponent("Chronos");
        try FileManager.default.createDirectory(at: sidecar, withIntermediateDirectories: true);
        try Data("sidecar".utf8).write(to: sidecar.appendingPathComponent("marker.txt"));
        
        return store;
    }
    
    func testStagedMigrationMovesTheStoreAndRemembersTheNewLocation() throws {
        let source = root.appendingPathComponent("old");
        let destination = root.appendingPathComponent("new");
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true);
        let store = try makeStore(in: source);
        
        let manager = StorageManager.shared;
        let customKey = StorageManager.customStoragePathKey;
        let pendingKey = StorageManager.pendingMigrationKey;
        let originalCustom = UserDefaults.standard.string(forKey: customKey);
        let originalPending = UserDefaults.standard.string(forKey: pendingKey);
        defer {
            if let originalCustom = originalCustom {
                UserDefaults.standard.set(originalCustom, forKey: customKey);
            } else {
                UserDefaults.standard.removeObject(forKey: customKey);
            }
            if let originalPending = originalPending {
                UserDefaults.standard.set(originalPending, forKey: pendingKey);
            } else {
                UserDefaults.standard.removeObject(forKey: pendingKey);
            }
        }
        
        UserDefaults.standard.set(source.absoluteString, forKey: customKey);
        
        manager.stageMigration(to: destination);
        XCTAssertTrue(manager.hasPendingMigration);
        
        let applied = manager.applyPendingMigrationIfNeeded();
        
        XCTAssertTrue(applied);
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store").path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store-wal").path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos/marker.txt").path));
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path), "The old store should be gone");
        
        XCTAssertFalse(manager.hasPendingMigration, "The pending migration should be cleared");
        XCTAssertEqual(normalized(manager.storeURL.deletingLastPathComponent().path), normalized(destination.path));
    }
    
    func testStagedMigrationToTheDefaultLocationClearsTheCustomPath() throws {
        let manager = StorageManager.shared;
        let customKey = StorageManager.customStoragePathKey;
        let pendingKey = StorageManager.pendingMigrationKey;
        let originalCustom = UserDefaults.standard.string(forKey: customKey);
        let originalPending = UserDefaults.standard.string(forKey: pendingKey);
        defer {
            if let originalCustom = originalCustom {
                UserDefaults.standard.set(originalCustom, forKey: customKey);
            } else {
                UserDefaults.standard.removeObject(forKey: customKey);
            }
            if let originalPending = originalPending {
                UserDefaults.standard.set(originalPending, forKey: pendingKey);
            } else {
                UserDefaults.standard.removeObject(forKey: pendingKey);
            }
        }
        
        UserDefaults.standard.set(root.absoluteString, forKey: customKey);
        manager.stageMigration(to: manager.defaultDirectory);
        
        XCTAssertTrue(manager.applyPendingMigrationIfNeeded());
        XCTAssertFalse(manager.isUsingCustomLocation, "The custom location should be forgotten");
    }
    
    /// Strips a trailing slash so directory URLs can be compared.
    private func normalized(_ path: String) -> String {
        return path.hasSuffix("/") ? String(path.dropLast()) : path;
    }
    
    func testMigrationMovesStoreSidecarsAndSupportDirectory() throws {
        let source = root.appendingPathComponent("source");
        let destination = root.appendingPathComponent("destination");
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true);
        let store = try makeStore(in: source);
        
        let manager = StorageManager.shared;
        try manager.migrateStoreFiles(from: store, to: destination.appendingPathComponent("Chronos.store"));
        
        // Everything landed in the new folder.
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store").path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store-wal").path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store-shm").path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos/marker.txt").path));
        
        // And nothing is left behind.
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: source.path);
        XCTAssertTrue(leftovers.isEmpty, "The source folder should be empty after a migration, found: \(leftovers)");
    }
    
    func testMigrationCreatesTheDestinationFolder() throws {
        let source = root.appendingPathComponent("source");
        let destination = root.appendingPathComponent("nested/destination");
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true);
        let store = try makeStore(in: source);
        
        try StorageManager.shared.migrateStoreFiles(from: store, to: destination.appendingPathComponent("Chronos.store"));
        
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.appendingPathComponent("Chronos.store").path));
    }
    
    func testMigrationReplacesAnExistingStoreAtTheDestination() throws {
        let source = root.appendingPathComponent("source");
        let destination = root.appendingPathComponent("destination");
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true);
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true);
        let store = try makeStore(in: source);
        
        let stale = destination.appendingPathComponent("Chronos.store");
        try Data("old".utf8).write(to: stale);
        
        try StorageManager.shared.migrateStoreFiles(from: store, to: stale);
        
        let contents = try Data(contentsOf: stale);
        XCTAssertEqual(String(decoding: contents, as: UTF8.self), "sqlite", "The stale store should have been replaced");
    }
    
    func testMigrationWithNoStoreMovesNothing() throws {
        let source = root.appendingPathComponent("source");
        let destination = root.appendingPathComponent("destination");
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true);
        
        let store = source.appendingPathComponent("Chronos.store");
        try StorageManager.shared.migrateStoreFiles(from: store, to: destination.appendingPathComponent("Chronos.store"));
        
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path));
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.path), "The destination folder should still be created");
    }
    
    func testCustomLocationIsRememberedAndForgotten() {
        let manager = StorageManager.shared;
        let key = StorageManager.customStoragePathKey;
        let original = UserDefaults.standard.string(forKey: key);
        defer {
            if let original = original {
                UserDefaults.standard.set(original, forKey: key);
            } else {
                UserDefaults.standard.removeObject(forKey: key);
            }
        }
        
        let directory = root.appendingPathComponent("custom");
        manager.commitCustomDirectory(directory);
        
        XCTAssertTrue(manager.isUsingCustomLocation);
        XCTAssertEqual(normalized(manager.storeURL.deletingLastPathComponent().path), normalized(directory.path));
        
        UserDefaults.standard.removeObject(forKey: key);
        XCTAssertFalse(manager.isUsingCustomLocation);
        XCTAssertTrue(manager.storeURL.lastPathComponent == "Chronos.store");
    }
}
