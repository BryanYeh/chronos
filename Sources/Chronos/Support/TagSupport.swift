import Foundation;
import SwiftData;
import Observation;

/// A tag with how often it has been used and when it was last used.
struct TagSuggestion: Identifiable, Hashable {
    let name: String;
    let count: Int;
    let lastUsed: Date;
    
    var id: String { return name; }
}

/// Helpers for working with the plain string tags stored on time entries.
enum TagHelper {
    /// Every tag currently in use, most used first.
    static func allTags(in entries: [TimeEntry]) -> [TagSuggestion] {
        var counts: [String: Int] = [:];
        var lastUsed: [String: Date] = [:];
        
        for entry in entries {
            for tag in entry.tagNames {
                let name = tag.trimmingCharacters(in: .whitespacesAndNewlines);
                guard !name.isEmpty else {
                    continue;
                }
                counts[name, default: 0] += 1;
                if let existing = lastUsed[name] {
                    lastUsed[name] = max(existing, entry.startTime);
                } else {
                    lastUsed[name] = entry.startTime;
                }
            }
        }
        
        return counts
            .map { TagSuggestion(name: $0.key, count: $0.value, lastUsed: lastUsed[$0.key] ?? .distantPast) }
            .sorted { lhs, rhs in
                if lhs.count == rhs.count {
                    return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending;
                }
                return lhs.count > rhs.count;
            };
    }
    
    /// The most recently used tags, newest first.
    static func recentlyUsed(in entries: [TimeEntry], limit: Int = 10) -> [TagSuggestion] {
        let sorted = allTags(in: entries).sorted { lhs, rhs in
            if lhs.lastUsed == rhs.lastUsed {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending;
            }
            return lhs.lastUsed > rhs.lastUsed;
        };
        return Array(sorted.prefix(limit));
    }
    
    /// Tags matching what the user has typed so far.
    static func matching(_ query: String, in suggestions: [TagSuggestion], limit: Int = 6) -> [TagSuggestion] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines);
        guard !trimmed.isEmpty else {
            return [];
        }
        let matches = suggestions.filter { $0.name.localizedCaseInsensitiveContains(trimmed) };
        return Array(matches.prefix(limit));
    }
}

/// Keeps track of tags the user has retired.
///
/// Tags are only strings on the entries, so hiding a tag removes it from the
/// suggestions but never touches the history of past time entries.
@MainActor
@Observable
final class TagStore {
    private(set) var hiddenTags: Set<String> = [];
    
    private let defaults: UserDefaults;
    private let key = "hiddenTags";
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults;
        self.hiddenTags = Set(defaults.stringArray(forKey: key) ?? []);
    }
    
    func isHidden(_ tag: String) -> Bool {
        return hiddenTags.contains(tag);
    }
    
    func hide(_ tag: String) {
        hiddenTags.insert(tag);
        persist();
    }
    
    func restore(_ tag: String) {
        hiddenTags.remove(tag);
        persist();
    }
    
    func restoreAll() {
        hiddenTags = [];
        persist();
    }
    
    /// Removes hidden tags from a suggestion list.
    func filter(_ suggestions: [TagSuggestion]) -> [TagSuggestion] {
        return suggestions.filter { !hiddenTags.contains($0.name) };
    }
    
    private func persist() {
        defaults.set(Array(hiddenTags).sorted(), forKey: key);
    }
}
