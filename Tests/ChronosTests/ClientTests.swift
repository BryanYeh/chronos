import XCTest;
import SwiftData;
@testable import Chronos;

final class ClientTests: XCTestCase {
    func testAddressBlockJoinsThePartsOnSeparateLines() {
        let client = Client(
            name: "Acme",
            email: "billing@acme.test",
            address: "1 Infinite Loop",
            city: "Cupertino",
            state: "CA",
            zip: "95014"
        );
        
        XCTAssertEqual(client.addressBlock, "1 Infinite Loop\nCupertino, CA 95014");
    }
    
    func testAddressBlockOmitsMissingParts() {
        let streetOnly = Client(name: "A", address: "1 Infinite Loop");
        XCTAssertEqual(streetOnly.addressBlock, "1 Infinite Loop");
        
        let localityOnly = Client(name: "B", city: "Cupertino", state: "CA");
        XCTAssertEqual(localityOnly.addressBlock, "Cupertino, CA");
        
        let empty = Client(name: "C");
        XCTAssertEqual(empty.addressBlock, "");
    }
    
    /// New attributes need a default value, otherwise SwiftData cannot migrate an
    /// existing store that already has rows.
    func testNewAddressFieldsHaveDefaults() {
        let client = Client(name: "Acme", address: "1 Infinite Loop");
        
        XCTAssertEqual(client.city, "");
        XCTAssertEqual(client.state, "");
        XCTAssertEqual(client.zip, "");
    }
    
    @MainActor
    func testEditorSavesTheSeparateAddressFields() throws {
        let container = try ModelContainer(
            for: Client.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        );
        let context = container.mainContext;
        
        let editor = ClientEditorViewModel();
        editor.beginCreate();
        editor.name = "Acme";
        editor.address = "1 Infinite Loop";
        editor.city = "Cupertino";
        editor.state = "CA";
        editor.zip = "95014";
        
        XCTAssertTrue(editor.isValid);
        try editor.save(into: context);
        
        let clients = try context.fetch(FetchDescriptor<Client>());
        XCTAssertEqual(clients.count, 1);
        XCTAssertEqual(clients.first?.city, "Cupertino");
        XCTAssertEqual(clients.first?.state, "CA");
        XCTAssertEqual(clients.first?.zip, "95014");
    }
}
