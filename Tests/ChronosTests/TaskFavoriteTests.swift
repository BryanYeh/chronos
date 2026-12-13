import XCTest;
import SwiftData;
@testable import Chronos;

final class TaskFavoriteTests: XCTestCase {
    private func makeContainer() throws -> ModelContainer {
        return try ModelContainer(
            for: Client.self,
            Project.self,
            TimeEntry.self,
            Invoice.self,
            TaskFavorite.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        );
    }
    
    @MainActor
    func testFavouriteKeepsNameClientProjectAndBillable() {
        let client = Client(name: "Acme Co");
        let project = Project(name: "Website", clientId: client.id);
        
        let favorite = TaskFavorite(
            name: "Design work",
            clientId: client.id,
            projectId: project.id,
            isBillable: true
        );
        
        XCTAssertEqual(favorite.name, "Design work");
        XCTAssertEqual(favorite.clientId, client.id);
        XCTAssertEqual(favorite.projectId, project.id);
        XCTAssertTrue(favorite.isBillable);
    }
    
    @MainActor
    func testFavouriteIsPersisted() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let client = Client(name: "Acme Co");
        let project = Project(name: "Website", clientId: client.id);
        context.insert(client);
        context.insert(project);
        
        let favorite = TaskFavorite(
            name: "Design work",
            clientId: client.id,
            projectId: project.id,
            isBillable: false
        );
        context.insert(favorite);
        try context.save();
        
        let favorites = try context.fetch(FetchDescriptor<TaskFavorite>());
        XCTAssertEqual(favorites.count, 1);
        XCTAssertEqual(favorites.first?.name, "Design work");
        XCTAssertEqual(favorites.first?.projectId, project.id);
        XCTAssertEqual(favorites.first?.clientId, client.id);
        XCTAssertEqual(favorites.first?.isBillable, false);
    }
    
    @MainActor
    func testSortingIsCaseInsensitiveByName() {
        let older = TaskFavorite(name: "Beta", createdAt: Date(timeIntervalSince1970: 100));
        let newer = TaskFavorite(name: "Beta", createdAt: Date(timeIntervalSince1970: 200));
        let alpha = TaskFavorite(name: "alpha");
        
        let sorted = TaskFavorites.sorted([newer, older, alpha]);
        
        XCTAssertEqual(sorted.map { $0.name }, ["alpha", "Beta", "Beta"], "The names are sorted without regard to case");
        XCTAssertEqual(sorted.first { $0.name == "Beta" }?.createdAt, newer.createdAt, "Equal names keep the newest first");
    }
    
    @MainActor
    func testMatchingIgnoresCase() {
        let favorite = TaskFavorite(name: "Design Work");
        let project = Project(name: "Website");
        
        XCTAssertNotNil(TaskFavorites.matching(name: "design work", projectId: nil, in: [favorite]));
        XCTAssertNotNil(TaskFavorites.matching(name: "  DESIGN WORK  ", projectId: nil, in: [favorite]));
        XCTAssertNil(TaskFavorites.matching(name: "design work", projectId: project.id, in: [favorite]), "A different project is a different favourite");
    }
    
    @MainActor
    func testSavingTwiceUpdatesInsteadOfDuplicating() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Website");
        context.insert(project);
        
        let first = TaskFavorites.save(
            name: "Design work",
            clientId: nil,
            projectId: project.id,
            isBillable: true,
            in: [],
            context: context
        );
        XCTAssertNotNil(first);
        
        let second = TaskFavorites.save(
            name: "design work",
            clientId: nil,
            projectId: project.id,
            isBillable: false,
            in: [],
            context: context
        );
        
        let favorites = try context.fetch(FetchDescriptor<TaskFavorite>());
        XCTAssertEqual(favorites.count, 1, "The favourite is updated, not duplicated");
        XCTAssertEqual(favorites.first?.isBillable, false);
        XCTAssertEqual(second?.id, first?.id);
    }
    
    @MainActor
    func testRemovingAFavouriteDeletesIt() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Website");
        context.insert(project);
        
        TaskFavorites.save(
            name: "Design work",
            clientId: nil,
            projectId: project.id,
            isBillable: true,
            in: [],
            context: context
        );
        
        let favorites = try context.fetch(FetchDescriptor<TaskFavorite>());
        XCTAssertEqual(favorites.count, 1);
        
        TaskFavorites.remove(name: "Design work", projectId: project.id, in: favorites, context: context);
        
        let remaining = try context.fetch(FetchDescriptor<TaskFavorite>());
        XCTAssertTrue(remaining.isEmpty, "The favourite is gone");
    }
    
    @MainActor
    func testFavouriteWithADeletedProjectFallsBackToTheClient() {
        let client = Client(name: "Acme Co");
        let project = Project(name: "Website", clientId: client.id);
        let favorite = TaskFavorite(
            name: "Design work",
            clientId: client.id,
            projectId: project.id,
            isBillable: true
        );
        
        XCTAssertNil(favorite.resolvedProject(in: []), "The project is gone");
        XCTAssertEqual(favorite.resolvedClient(in: [], clients: [client])?.id, client.id, "The stored client is used instead");
    }
    
    @MainActor
    func testArchivedProjectIsNotResolved() {
        let client = Client(name: "Acme Co");
        let project = Project(name: "Website", clientId: client.id);
        project.isArchived = true;
        let favorite = TaskFavorite(
            name: "Design work",
            clientId: client.id,
            projectId: project.id,
            isBillable: true
        );
        
        XCTAssertNil(favorite.resolvedProject(in: [project]), "An archived project is not applied");
        XCTAssertEqual(favorite.resolvedClient(in: [project], clients: [client])?.id, client.id, "The client of the archived project is used");
    }
    
    @MainActor
    func testEmptyNameIsNotSaved() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let saved = TaskFavorites.save(
            name: "   ",
            clientId: nil,
            projectId: nil,
            isBillable: true,
            in: [],
            context: context
        );
        
        XCTAssertNil(saved, "An empty name is not saved");
        let favorites = try context.fetch(FetchDescriptor<TaskFavorite>());
        XCTAssertTrue(favorites.isEmpty);
    }
}
