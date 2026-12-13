import SwiftUI;
import SwiftData;

/// The timer screen: the active timer on top, today's entries below.
///
/// Today's list behaves exactly like the full entries screen — select, resume, edit,
/// duplicate, delete — minus the day grouping, since everything here is from today.
struct TimerScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \TaskFavorite.createdAt, order: .reverse) private var favoriteTasks: [TaskFavorite];
    
    @State private var editor: EntryEditorViewModel = EntryEditorViewModel();
    @State private var isPresentingEditor: Bool = false;
    @State private var selection: EntrySelectionViewModel = EntrySelectionViewModel();
    
    private var todaysEntries: [TimeEntry] {
        let calendar = Calendar.current;
        return entries.filter { calendar.isDateInToday($0.startTime) };
    }
    
    private var selectedEntries: [TimeEntry] {
        return todaysEntries.filter { selection.isSelected($0) };
    }
    
    /// The saved task favourites, sorted by name.
    private var favorites: [TaskFavorite] {
        return TaskFavorites.sorted(favoriteTasks);
    }
    
    var body: some View {
        VStack(spacing: 0) {
            TimerPanel()
            Divider();
            
            VStack(spacing: 0) {
                header;
                
                if todaysEntries.isEmpty {
                    emptyState;
                } else {
                    EntryListView(
                        entries: todaysEntries,
                        projects: projects,
                        selection: selection,
                        onResume: resume,
                        onEdit: openEditor,
                        onDuplicate: duplicate,
                        onAddToFavorites: addToFavorites
                    );
                }
            }
        }
        .sheet(isPresented: $isPresentingEditor) {
            EntryEditorView(vm: editor, projects: projects)
        }
    }
    
    // MARK: - Header
    
    private var header: some View {
        HStack {
            Text("Today")
                .font(.headline);
            Text(DurationFormatter.compact(totalSeconds))
                .font(.callout)
                .foregroundStyle(.secondary);
            
            Spacer();
            
            if selection.selectedCount > 0 {
                Text("\(selection.selectedCount) selected")
                    .font(.callout)
                    .foregroundStyle(.secondary);
                
                Button(role: .destructive) {
                    selection.requestDeletion(of: selectedEntries);
                } label: {
                    Label("Delete Selected", systemImage: "trash");
                }
                .disabled(selectedEntries.isEmpty);
                
                Button {
                    selection.selectedIds = [];
                } label: {
                    Text("Clear");
                }
                .buttonStyle(.link);
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8);
    }
    
    private var totalSeconds: Int {
        return todaysEntries.reduce(0) { $0 + $1.duration(asOf: Date()) };
    }
    
    // MARK: - Empty state
    
    /// Shown instead of the list when nothing has been tracked today.
    private var emptyState: some View {
        Text("No time tracked today.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 12);
    }
    
    // MARK: - Actions
    
    private func project(for entry: TimeEntry) -> Project? {
        guard let projectId = entry.projectId else {
            return nil;
        }
        return projects.first(where: { $0.id == projectId });
    }
    
    private func openEditor(for entry: TimeEntry) {
        let clientId = project(for: entry)?.clientId;
        editor.beginEditing(entry, projectClientId: clientId);
        isPresentingEditor = true;
    }
    
    private func duplicate(_ entry: TimeEntry) {
        let copy = TimeEntry(
            description: entry.taskDescription,
            startTime: entry.startTime,
            endTime: entry.endTime,
            projectId: entry.projectId,
            tagNames: entry.tagNames,
            isBillable: entry.isBillable,
            customHourlyRate: entry.customHourlyRate
        );
        modelContext.insert(copy);
        try? modelContext.save();
    }
    
    /// Starts a new entry mirroring the given one, or stops it when it is the running one.
    private func resume(_ entry: TimeEntry) {
        if appState.timer.activeEntry?.id == entry.id {
            appState.timer.stop();
        } else {
            appState.timer.startCopy(of: entry);
        }
    }
    
    /// Saves the entry as a favourite, so it can be started again in one click.
    ///
    /// A task that is already a favourite is refreshed instead of duplicated.
    private func addToFavorites(_ entry: TimeEntry) {
        let project = project(for: entry);
        TaskFavorites.save(
            name: entry.taskDescription,
            clientId: project?.clientId,
            projectId: entry.projectId,
            isBillable: entry.isBillable,
            in: favorites,
            context: modelContext
        );
    }
}
