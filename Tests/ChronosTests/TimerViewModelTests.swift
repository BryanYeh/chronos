import XCTest;
import SwiftData;
@testable import Chronos;

final class TimerViewModelTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        var components = DateComponents();
        components.year = year;
        components.month = month;
        components.day = day;
        components.hour = hour;
        components.minute = minute;
        return Calendar.current.date(from: components)!;
    }
    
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
    func testStartCopyCreatesANewRunningEntryWithTheSameDetails() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100);
        let original = TimeEntry(
            description: "Design work",
            startTime: date(2026, 6, 1, 9),
            endTime: date(2026, 6, 1, 11),
            projectId: project.id,
            tagNames: ["billing"],
            isBillable: true
        );
        context.insert(project);
        context.insert(original);
        try context.save();
        
        let model = TimerViewModel(modelContext: context);
        XCTAssertFalse(model.isRunning);
        
        model.startCopy(of: original);
        
        XCTAssertTrue(model.isRunning, "The copy should be running");
        
        let entries = try context.fetch(FetchDescriptor<TimeEntry>());
        XCTAssertEqual(entries.count, 2, "A new entry should have been created");
        
        let copy = try XCTUnwrap(entries.first(where: { $0.id != original.id }));
        XCTAssertEqual(copy.taskDescription, "Design work");
        XCTAssertEqual(copy.projectId, project.id);
        XCTAssertEqual(copy.tagNames, ["billing"]);
        XCTAssertTrue(copy.isBillable);
        XCTAssertNil(copy.endTime, "The copy should still be running");
        XCTAssertEqual(model.activeEntry?.id, copy.id);
    }
    
    @MainActor
    func testStartCopyDoesNothingWhileAnotherEntryIsRunning() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let original = TimeEntry(
            description: "Old",
            startTime: date(2026, 6, 1, 9),
            endTime: date(2026, 6, 1, 10)
        );
        context.insert(original);
        try context.save();
        
        let model = TimerViewModel(modelContext: context);
        model.start(description: "Running", projectId: nil);
        XCTAssertTrue(model.isRunning);
        
        model.startCopy(of: original);
        
        let entries = try context.fetch(FetchDescriptor<TimeEntry>());
        XCTAssertEqual(entries.count, 2, "No extra copy should be created while a timer runs");
        XCTAssertEqual(model.activeEntry?.taskDescription, "Running");
    }
}
