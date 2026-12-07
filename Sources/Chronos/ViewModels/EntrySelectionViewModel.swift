import Foundation;
import SwiftData;
import Observation;

/// Selection and deletion state shared by the entries list on the timer screen and the
/// full entries screen.
@MainActor
@Observable
final class EntrySelectionViewModel {
    var selectedIds: Set<UUID> = [];
    var pendingDeletion: [TimeEntry] = [];
    var blockedDeletionMessage: String?;
    
    var selectedCount: Int {
        return selectedIds.count;
    }
    
    func isSelected(_ entry: TimeEntry) -> Bool {
        return selectedIds.contains(entry.id);
    }
    
    func toggle(_ entry: TimeEntry) {
        if selectedIds.contains(entry.id) {
            selectedIds.remove(entry.id);
        } else {
            selectedIds.insert(entry.id);
        }
    }
    
    func areAllSelected(_ entries: [TimeEntry]) -> Bool {
        return !entries.isEmpty && entries.allSatisfy { selectedIds.contains($0.id) };
    }
    
    func select(_ entries: [TimeEntry], selected: Bool) {
        for entry in entries {
            if selected {
                selectedIds.insert(entry.id);
            } else {
                selectedIds.remove(entry.id);
            }
        }
    }
    
    func requestDeletion(of entries: [TimeEntry]) {
        pendingDeletion = entries;
    }
    
    /// Deletes the given entries and clears them from the selection.
    func delete(_ entries: [TimeEntry], in context: ModelContext) {
        for entry in entries {
            context.delete(entry);
            selectedIds.remove(entry.id);
        }
        try? context.save();
        pendingDeletion = [];
    }
}
