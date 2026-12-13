import XCTest;
import SwiftData;
@testable import Chronos;

final class ProjectFavoritesTests: XCTestCase {
    private func makeContainer() throws -> ModelContainer {
        return try ModelContainer(
            for: Client.self,
            Project.self,
            TimeEntry.self,
            Invoice.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        );
    }
    
    @MainActor
    func testNewProjectsAreNotFavorites() {
        let project = Project(name: "Website");
        
        XCTAssertFalse(project.isFavorite);
    }
    
    @MainActor
    func testFavoritesComeFirstInThePicker() {
        let alpha = Project(name: "Alpha");
        let beta = Project(name: "Beta");
        let gamma = Project(name: "Gamma");
        beta.isFavorite = true;
        gamma.isFavorite = true;
        
        let groups = ProjectOrdering.favoritesFirst([alpha, beta, gamma]);
        
        XCTAssertEqual(groups.favorites.map { $0.name }, ["Beta", "Gamma"], "The favorites come first, in their original order");
        XCTAssertEqual(groups.others.map { $0.name }, ["Alpha"], "The rest keeps its order too");
    }
    
    @MainActor
    func testFavoritingIsPersisted() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Website");
        context.insert(project);
        try context.save();
        
        project.isFavorite = true;
        try context.save();
        
        let projects = try context.fetch(FetchDescriptor<Project>());
        XCTAssertEqual(projects.count, 1);
        XCTAssertTrue(projects.first?.isFavorite == true, "The favorite flag survives a save");
    }
    
    @MainActor
    func testArchivedProjectsStayOutOfThePicker() {
        let archived = Project(name: "Archived");
        let active = Project(name: "Active");
        archived.isArchived = true;
        archived.isFavorite = true;
        
        // The caller filters the archived projects out before splitting the list.
        let visible = [archived, active].filter { !$0.isArchived };
        let groups = ProjectOrdering.favoritesFirst(visible);
        
        XCTAssertTrue(groups.favorites.isEmpty, "An archived project does not come back as a favorite");
        XCTAssertEqual(groups.others.map { $0.name }, ["Active"]);
    }
}
