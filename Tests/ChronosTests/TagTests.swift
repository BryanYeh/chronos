import XCTest;
import SwiftData;
@testable import Chronos;

final class TagTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        var components = DateComponents();
        components.year = year;
        components.month = month;
        components.day = day;
        components.hour = 12;
        return Calendar.current.date(from: components)!;
    }
    
    private func entry(_ tags: [String], on day: Int) -> TimeEntry {
        return TimeEntry(
            description: "Work",
            startTime: date(2026, 6, day),
            endTime: date(2026, 6, day).addingTimeInterval(3600),
            tagNames: tags
        );
    }
    
    func testAllTagsCountsUsageAndTracksLastUsed() {
        let entries = [
            entry(["billing", "design"], on: 1),
            entry(["billing"], on: 5),
            entry(["billing", "urgent"], on: 9)
        ];
        
        let tags = TagHelper.allTags(in: entries);
        
        XCTAssertEqual(tags.count, 3);
        XCTAssertEqual(tags.first?.name, "billing", "The most used tag comes first");
        XCTAssertEqual(tags.first?.count, 3);
        XCTAssertEqual(tags.first(where: { $0.name == "design" })?.lastUsed, date(2026, 6, 1));
        XCTAssertEqual(tags.first(where: { $0.name == "urgent" })?.lastUsed, date(2026, 6, 9));
    }
    
    func testRecentlyUsedSortsByMostRecent() {
        let entries = [
            entry(["old"], on: 1),
            entry(["newest"], on: 9),
            entry(["middle"], on: 5)
        ];
        
        let recent = TagHelper.recentlyUsed(in: entries, limit: 2);
        
        XCTAssertEqual(recent.count, 2);
        XCTAssertEqual(recent[0].name, "newest");
        XCTAssertEqual(recent[1].name, "middle");
    }
    
    func testMatchingFiltersTheSuggestions() {
        let suggestions = [
            TagSuggestion(name: "billing", count: 2, lastUsed: Date()),
            TagSuggestion(name: "design", count: 1, lastUsed: Date()),
            TagSuggestion(name: "urgent", count: 1, lastUsed: Date())
        ];
        
        XCTAssertEqual(TagHelper.matching("bill", in: suggestions).map { $0.name }, ["billing"]);
        XCTAssertEqual(TagHelper.matching("e", in: suggestions).count, 2);
        XCTAssertTrue(TagHelper.matching("", in: suggestions).isEmpty);
    }
    
    @MainActor
    func testHidingATagRemovesItFromSuggestionsButKeepsItOnEntries() {
        let suite = "chronos-tag-tests-\(UUID().uuidString)";
        let defaults = try? XCTUnwrap(UserDefaults(suiteName: suite));
        defer { defaults?.removePersistentDomain(forName: suite); }
        
        let store = TagStore(defaults: defaults!);
        let entries = [entry(["billing", "typo"], on: 1)];
        let suggestions = TagHelper.allTags(in: entries);
        
        store.hide("typo");
        
        XCTAssertTrue(store.isHidden("typo"));
        XCTAssertEqual(store.filter(suggestions).map { $0.name }, ["billing"]);
        
        // The entry itself keeps its tags.
        XCTAssertEqual(entries[0].tagNames, ["billing", "typo"]);
        
        store.restore("typo");
        XCTAssertFalse(store.isHidden("typo"));
        XCTAssertEqual(store.filter(suggestions).count, 2);
    }
}
