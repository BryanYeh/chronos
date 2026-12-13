import SwiftUI;
import SwiftData;

/// The shared entries list, used by the timer screen and the entries screen.
///
/// Rows offer the same actions everywhere: select, resume/stop, edit, duplicate and
/// delete, plus a multi-select delete.
struct EntryListView: View {
    let entries: [TimeEntry];
    let projects: [Project];
    @Bindable var selection: EntrySelectionViewModel;
    let onResume: (TimeEntry) -> Void;
    let onEdit: (TimeEntry) -> Void;
    let onDuplicate: (TimeEntry) -> Void;
    let onAddToFavorites: (TimeEntry) -> Void;
    
    var body: some View {
        List {
            ForEach(entries) { entry in
                EntryRow(
                    entry: entry,
                    project: project(for: entry),
                    now: Date(),
                    isSelected: selection.isSelected(entry),
                    onToggleSelection: {
                        selection.toggle(entry);
                    },
                    onResume: {
                        onResume(entry);
                    },
                    onEdit: {
                        onEdit(entry);
                    },
                    onDuplicate: {
                        onDuplicate(entry);
                    },
                    onAddToFavorites: {
                        onAddToFavorites(entry);
                    },
                    onDelete: {
                        selection.requestDeletion(of: [entry]);
                    }
                );
            }
        }
        .listStyle(.inset)
        .entryDeletionDialogs(selection)
    }
    
    private func project(for entry: TimeEntry) -> Project? {
        guard let projectId = entry.projectId else {
            return nil;
        }
        return projects.first(where: { $0.id == projectId });
    }
}
