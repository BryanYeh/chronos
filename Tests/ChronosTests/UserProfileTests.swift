import XCTest;
@testable import Chronos;

final class UserProfileTests: XCTestCase {
    private var suiteName: String = "";
    private var defaults: UserDefaults!
    
    override func setUpWithError() throws {
        suiteName = "chronos-profile-tests-\(UUID().uuidString)";
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName));
    }
    
    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName);
    }
    
    @MainActor
    func testEditsAreNotPersistedUntilSaved() throws {
        let profile = UserProfile(defaults: defaults);
        
        profile.firstName = "Jordan";
        profile.company = "Ellis Design Studio";
        
        XCTAssertTrue(profile.hasUnsavedChanges);
        XCTAssertNil(defaults.string(forKey: "profileFirstName"), "Nothing should be written before Save");
        
        profile.save();
        
        XCTAssertFalse(profile.hasUnsavedChanges);
        XCTAssertEqual(defaults.string(forKey: "profileFirstName"), "Jordan");
        XCTAssertEqual(defaults.string(forKey: "profileCompany"), "Ellis Design Studio");
    }
    
    @MainActor
    func testRevertDiscardsEdits() throws {
        let profile = UserProfile(defaults: defaults);
        profile.firstName = "Jordan";
        profile.save();
        
        profile.firstName = "Someone Else";
        XCTAssertTrue(profile.hasUnsavedChanges);
        
        profile.revert();
        
        XCTAssertEqual(profile.firstName, "Jordan");
        XCTAssertFalse(profile.hasUnsavedChanges);
    }
    
    @MainActor
    func testSavedValuesAreLoadedOnInit() throws {
        defaults.set("Jordan", forKey: "profileFirstName");
        defaults.set("Ellis", forKey: "profileLastName");
        defaults.set("CA", forKey: "profileState");
        
        let profile = UserProfile(defaults: defaults);
        
        XCTAssertEqual(profile.firstName, "Jordan");
        XCTAssertEqual(profile.lastName, "Ellis");
        XCTAssertFalse(profile.hasUnsavedChanges);
        XCTAssertEqual(profile.fullName, "Jordan Ellis");
        XCTAssertEqual(profile.locality, "CA");
    }
    
    @MainActor
    func testSenderUsesTheSavedDetailsNotTheEdits() throws {
        let profile = UserProfile(defaults: defaults);
        profile.firstName = "Jordan";
        profile.lastName = "Ellis";
        profile.save();
        
        profile.firstName = "Changed";
        
        XCTAssertEqual(profile.sender.name, "Jordan Ellis", "The invoice should use the saved details");
    }
}
