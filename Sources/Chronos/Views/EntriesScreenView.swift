import SwiftUI;
import SwiftData;

struct EntriesScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \TaskFavorite.createdAt, order: .reverse) private var favoriteTasks: [TaskFavorite];
    
    @State private var editor: EntryEditorViewModel = EntryEditorViewModel();
    @State private var isPresentingEditor: Bool = false;
    @State private var searchText: String = "";
    @State private var selection: EntrySelectionViewModel = EntrySelectionViewModel();
    /// When set, the list shows only entries carrying this tag.
    @State private var selectedTag: String?;
    
    private var filteredEntries: [TimeEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines);
        return entries.filter { entry in
            if let selectedTag = selectedTag, !entry.tagNames.contains(selectedTag) {
                return false;
            }
            guard !query.isEmpty else {
                return true;
            }
            if entry.taskDescription.localizedCaseInsensitiveContains(query) {
                return true;
            }
            if entry.tagNames.contains(where: { $0.localizedCaseInsensitiveContains(query) }) {
                return true;
            }
            if let project = project(for: entry), project.name.localizedCaseInsensitiveContains(query) {
                return true;
            }
            return false;
        };
    }
    
    private var groupedEntries: [(day: Date, entries: [TimeEntry])] {
        let calendar = Calendar.current;
        let groups = Dictionary(grouping: filteredEntries) { calendar.startOfDay(for: $0.startTime) };
        return groups
            .map { (day: $0.key, entries: $0.value) }
            .sorted { $0.day > $1.day };
    }
    
    /// The saved task favourites, sorted by name.
    private var favorites: [TaskFavorite] {
        return TaskFavorites.sorted(favoriteTasks);
    }
    
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            
            if filteredEntries.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(groupedEntries, id: \.day) { group in
                        Section {
                            ForEach(group.entries) { entry in
                                EntryRow(
                                    entry: entry,
                                    project: project(for: entry),
                                    now: Date(),
                                    isSelected: selection.isSelected(entry),
                                    onToggleSelection: {
                                        selection.toggle(entry);
                                    },
                                    onResume: {
                                        resume(entry);
                                    },
                                    onEdit: {
                                        openEditor(for: entry);
                                    },
                                    onDuplicate: {
                                        duplicate(entry);
                                    },
                                    onAddToFavorites: {
                                        addToFavorites(entry);
                                    },
                                    onDelete: {
                                        selection.requestDeletion(of: [entry]);
                                    },
                                    onTagClick: { tag in
                                        selectedTag = tag;
                                    }
                                );
                            }
                        } header: {
                            HStack {
                                Toggle(isOn: Binding(
                                    get: { selection.areAllSelected(group.entries); },
                                    set: { selection.select(group.entries, selected: $0); }
                                )) {
                                    EmptyView();
                                }
                                .labelsHidden()
                                .toggleStyle(.checkbox)
                                .help(selection.areAllSelected(group.entries) ? "Deselect this day" : "Select this day");
                                
                                Text(group.day.formatted(date: .abbreviated, time: .omitted));
                                Spacer();
                                Text(DurationFormatter.compact(group.entries.reduce(0) { $0 + $1.duration(asOf: Date()) }))
                                    .foregroundStyle(.secondary);
                            }
                        }
                    }
                }
                .listStyle(.inset);
            }
        }
        .sheet(isPresented: $isPresentingEditor) {
            EntryEditorView(vm: editor, projects: projects)
        }
        .entryDeletionDialogs(selection)
    }
    
    // MARK: - Toolbar
    
    private var toolbar: some View {
        HStack {
            Text("Entries")
                .font(.title2.bold());
            Spacer();
            
            if selection.selectedCount > 0 {
                Text("\(selection.selectedCount) selected")
                    .font(.callout)
                    .foregroundStyle(.secondary);
                
                Button(role: .destructive) {
                    selection.requestDeletion(of: filteredEntries.filter { selection.isSelected($0) });
                } label: {
                    Label("Delete Selected", systemImage: "trash");
                }
                .disabled(filteredEntries.filter { selection.isSelected($0) }.isEmpty);
                
                Button {
                    selection.selectedIds = [];
                } label: {
                    Text("Clear");
                }
                .buttonStyle(.link);
            }
            
            if let selectedTag = selectedTag {
                TagChip(text: selectedTag, isActive: true, onRemove: {
                    self.selectedTag = nil;
                });
            }
            
            TextField("Search", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 220);
            
            Button {
                editor.beginCreate();
                isPresentingEditor = true;
            } label: {
                Label("Add Entry", systemImage: "plus");
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10);
    }
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: searchText.isEmpty ? "list.bullet.rectangle" : "magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(.tertiary);
            Text(searchText.isEmpty ? "No time entries yet" : "No entries match “\(searchText)”")
                .foregroundStyle(.secondary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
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
