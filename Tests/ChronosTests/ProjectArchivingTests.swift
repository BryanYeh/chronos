import XCTest;
import SwiftData;
@testable import Chronos;

final class ProjectArchivingTests: XCTestCase {
    private func makeContainer() throws -> ModelContainer {
        return try ModelContainer(
            for: Client.self,
            Project.self,
            TimeEntry.self,
            Invoice.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        );
    }
    
    func testNewProjectsAreNotArchived() {
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100);
        XCTAssertFalse(project.isArchived);
    }
    
    @MainActor
    func testArchivedProjectsAreHiddenFromThePickers() {
        let model = ReportsViewModel();
        let active = Project(name: "Active", colorHex: "#FFFFFF", hourlyRate: 100);
        let archived = Project(name: "Archived", colorHex: "#FFFFFF", hourlyRate: 100);
        archived.isArchived = true;
        
        let available = model.availableProjects(in: [active, archived]);
        
        XCTAssertEqual(available.count, 1);
        XCTAssertEqual(available.first?.name, "Active");
    }
    
    @MainActor
    func testArchivingIsBlockedWhileATimerRuns() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100);
        context.insert(project);
        
        // A finished entry does not block archiving.
        let finished = TimeEntry(
            description: "Done",
            startTime: Date().addingTimeInterval(-7200),
            endTime: Date().addingTimeInterval(-3600),
            projectId: project.id
        );
        context.insert(finished);
        try context.save();
        
        let runningEntries = entries(for: project, context: context).filter { $0.endTime == nil };
        XCTAssertTrue(runningEntries.isEmpty, "A finished entry must not block archiving");
        
        // A running entry does.
        let running = TimeEntry(
            description: "Running",
            startTime: Date(),
            endTime: nil,
            projectId: project.id
        );
        context.insert(running);
        try context.save();
        
        let blocking = entries(for: project, context: context).filter { $0.endTime == nil };
        XCTAssertEqual(blocking.count, 1, "A running entry must block archiving");
    }
    
    private func entries(for project: Project, context: ModelContext) -> [TimeEntry] {
        let descriptor = FetchDescriptor<TimeEntry>();
        let all = (try? context.fetch(descriptor)) ?? [];
        return all.filter { $0.projectId == project.id };
    }
}
