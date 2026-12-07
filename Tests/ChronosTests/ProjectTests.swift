import XCTest;
import SwiftData;
@testable import Chronos;

final class ProjectTests: XCTestCase {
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
    func testAProjectRequiresAClient() {
        let vm = ProjectEditorViewModel();
        vm.name = "Website";
        
        XCTAssertNil(vm.clientId);
        XCTAssertFalse(vm.isValid(clients: [], projects: []));
        
        vm.clientId = UUID();
        XCTAssertTrue(vm.isValid(clients: [], projects: []));
    }
    
    @MainActor
    func testTheRateDefaultsToTheSelectedClientButCanBeChanged() {
        let client = Client(name: "Acme");
        client.hourlyRate = 150;
        
        let vm = ProjectEditorViewModel();
        vm.clientId = client.id;
        vm.applyClientRate(from: [client]);
        
        XCTAssertEqual(vm.hourlyRate, 150, "The rate should default to the client's rate");
        
        vm.hourlyRateText = "200";
        XCTAssertEqual(vm.hourlyRate, 200, "The rate should be editable");
    }
    
    @MainActor
    func testProjectNamesNeedNotBeUnique() {
        let acme = Client(name: "Acme");
        let other = Client(name: "Other");
        let existing = Project(name: "Website", colorHex: "#000000", hourlyRate: 0, clientId: acme.id);
        
        let vm = ProjectEditorViewModel();
        vm.name = "Website";
        vm.clientId = other.id;
        
        XCTAssertTrue(vm.isValid(clients: [acme, other], projects: [existing]), "Different clients may use the same project name");
    }
    
    @MainActor
    func testTheClientsRateIsPersisted() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let editor = ClientEditorViewModel();
        editor.beginCreate();
        editor.name = "Acme";
        editor.hourlyRateText = "125";
        
        XCTAssertTrue(editor.isValid);
        try editor.save(into: context);
        
        let clients = try context.fetch(FetchDescriptor<Client>());
        XCTAssertEqual(clients.first?.hourlyRate, 125);
    }
    
    @MainActor
    func testCreatingAProjectStoresTheClientAndRate() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let client = Client(name: "Acme");
        client.hourlyRate = 150;
        context.insert(client);
        try context.save();
        
        let vm = ProjectEditorViewModel();
        vm.beginCreate(clients: [client]);
        vm.name = "Website";
        vm.hourlyRateText = "180";
        
        XCTAssertEqual(vm.clientId, client.id);
        XCTAssertTrue(vm.isValid(clients: [client], projects: []));
        
        try vm.save(into: context, clients: [client], projects: []);
        
        let projects = try context.fetch(FetchDescriptor<Project>());
        XCTAssertEqual(projects.count, 1);
        XCTAssertEqual(projects.first?.clientId, client.id);
        XCTAssertEqual(projects.first?.hourlyRate, 180);
    }
}
