import SwiftUI;
import SwiftData;

struct ProjectsScreenView: View {
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \Client.name) private var clients: [Client];
    @Query(sort: \TimeEntry.startTime) private var entries: [TimeEntry];
    
    @State private var editor: ProjectEditorViewModel = ProjectEditorViewModel();
    @State private var isPresentingEditor: Bool = false;
    @State private var projectsPendingDeletion: [Project] = [];
    @State private var selectedProjectIds: Set<UUID> = [];
    @State private var blockedDeletionMessage: String?;
    @State private var showsArchived: Bool = false;
    @State private var archivingWarning: String?;
    
    /// The projects on screen — archived ones only when asked for.
    private var visibleProjects: [Project] {
        return showsArchived ? projects : projects.filter { !$0.isArchived };
    }
    
    /// Projects grouped by the client they belong to.
    private var groupedProjects: [(client: Client?, projects: [Project])] {
        let groups = Dictionary(grouping: visibleProjects) { $0.clientId };
        var result: [(client: Client?, projects: [Project])] = [];
        for (clientId, items) in groups {
            result.append((client: clients.first(where: { $0.id == clientId }), projects: items));
        }
        return result.sorted { lhs, rhs in
            let lhsName = lhs.client?.name ?? "";
            let rhsName = rhs.client?.name ?? "";
            if lhsName == rhsName {
                return lhsName.isEmpty;
            }
            return lhsName < rhsName;
        };
    }
    
    private var deletableSelectedProjects: [Project] {
        return projects.filter { selectedProjectIds.contains($0.id) };
    }
    
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            
            if projects.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(groupedProjects, id: \.client?.id) { group in
                        Section {
                            ForEach(group.projects) { project in
                                ProjectRow(
                                    project: project,
                                    isSelected: selectedProjectIds.contains(project.id),
                                    entryCount: entryCount(for: project),
                                    onToggleSelection: {
                                        toggleSelection(of: project);
                                    },
                                    onEdit: {
                                        editor.beginEditing(project, clients: clients);
                                        isPresentingEditor = true;
                                    },
                                    onDelete: {
                                        projectsPendingDeletion = [project];
                                    },
                                    onToggleArchive: {
                                        toggleArchive(project);
                                    },
                                    onToggleFavorite: {
                                        toggleFavorite(project);
                                    }
                                );
                            }
                        } header: {
                            HStack {
                                Toggle(isOn: Binding(
                                    get: { areAllSelected(in: group.projects); },
                                    set: { setSelection(for: group.projects, selected: $0); }
                                )) {
                                    EmptyView();
                                }
                                .labelsHidden()
                                .toggleStyle(.checkbox)
                                .help(areAllSelected(in: group.projects) ? "Deselect these projects" : "Select these projects");
                                
                                Text(group.client?.name ?? "No client")
                                    .font(.headline);
                                
                                if let client = group.client, client.hourlyRate > 0 {
                                    Text("· \(DurationFormatter.currency(client.hourlyRate))/hour")
                                        .foregroundStyle(.secondary);
                                }
                                
                                Spacer();
                                
                                Text("\(group.projects.count) project\(group.projects.count == 1 ? "" : "s")")
                                    .foregroundStyle(.secondary);
                            }
                        }
                    }
                }
                .listStyle(.inset);
            }
        }
        .sheet(isPresented: $isPresentingEditor) {
            ProjectEditorView(vm: editor, clients: clients, projects: projects);
        }
        .confirmationDialog(
            projectsPendingDeletion.count > 1 ? "Delete these projects?" : "Delete this project?",
            isPresented: Binding(
                get: { !projectsPendingDeletion.isEmpty; },
                set: { if !$0 { projectsPendingDeletion = []; } }
            ),
            presenting: projectsPendingDeletion
        ) { pending in
            Button(deleteButtonTitle(for: pending.count), role: .destructive) {
                delete(pending);
            }
            Button("Cancel", role: .cancel) { }
        } message: { pending in
            let entries = pending.count;
            return Text("\(entries) project\(entries == 1 ? "" : "s") will be permanently deleted. Time entries using them are kept and simply become unlinked.");
        }
        .alert("Project cannot be archived", isPresented: Binding(
            get: { archivingWarning != nil; },
            set: { if !$0 { archivingWarning = nil; } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(archivingWarning ?? "");
        }
        .alert("Project cannot be deleted", isPresented: Binding(
            get: { blockedDeletionMessage != nil; },
            set: { if !$0 { blockedDeletionMessage = nil; } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(blockedDeletionMessage ?? "");
        }
    }
    
    // MARK: - Toolbar
    
    private var toolbar: some View {
        HStack {
            Text("Projects")
                .font(.title2.bold());
            Spacer();
            
            if !selectedProjectIds.isEmpty {
                Text("\(selectedProjectIds.count) selected")
                    .font(.callout)
                    .foregroundStyle(.secondary);
                
                Button(role: .destructive) {
                    projectsPendingDeletion = deletableSelectedProjects;
                } label: {
                    Label("Delete Selected", systemImage: "trash");
                }
                .disabled(deletableSelectedProjects.isEmpty);
                
                Button {
                    selectedProjectIds = [];
                } label: {
                    Text("Clear");
                }
                .buttonStyle(.link);
            }
            
            Toggle("Show Archived", isOn: $showsArchived)
                .toggleStyle(.checkbox)
                .fixedSize();
            
            Button {
                editor.beginCreate(clients: clients);
                isPresentingEditor = true;
            } label: {
                Label("Add Project", systemImage: "plus");
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10);
    }
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "folder")
                .font(.largeTitle)
                .foregroundStyle(.tertiary);
            Text("No projects yet")
                .foregroundStyle(.secondary);
            Text("Create a project for a client to start tracking billable time.")
                .font(.caption)
                .foregroundStyle(.tertiary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
    
    private func deleteButtonTitle(for count: Int) -> String {
        return count > 1 ? "Delete \(count) Projects" : "Delete Project";
    }
    
    private func entryCount(for project: Project) -> Int {
        return entries.filter { $0.projectId == project.id }.count;
    }
    
    // MARK: - Selection
    
    private func toggleSelection(of project: Project) {
        if selectedProjectIds.contains(project.id) {
            selectedProjectIds.remove(project.id);
        } else {
            selectedProjectIds.insert(project.id);
        }
    }
    
    private func areAllSelected(in group: [Project]) -> Bool {
        return !group.isEmpty && group.allSatisfy { selectedProjectIds.contains($0.id) };
    }
    
    private func setSelection(for group: [Project], selected: Bool) {
        for project in group {
            if selected {
                selectedProjectIds.insert(project.id);
            } else {
                selectedProjectIds.remove(project.id);
            }
        }
    }
    
    // MARK: - Actions
    
    /// Adds a project to the favourites, or takes it out again.
    private func toggleFavorite(_ project: Project) {
        project.isFavorite.toggle();
        try? modelContext.save();
    }
    
    /// Archives a project — but not while one of its timers is still running.
    private func toggleArchive(_ project: Project) {
        if project.isArchived {
            project.isArchived = false;
            try? modelContext.save();
            return;
        }
        
        if let running = entries.first(where: { $0.projectId == project.id && $0.endTime == nil }) {
            let task = running.taskDescription.isEmpty ? "a running timer" : "“\(running.taskDescription)”";
            archivingWarning = "“\(project.name)” still has \(task) running. Stop it before archiving the project.";
            return;
        }
        
        project.isArchived = true;
        try? modelContext.save();
    }
    
    private func delete(_ pending: [Project]) {
        for project in pending {
            modelContext.delete(project);
        }
        try? modelContext.save();
        for project in pending {
            selectedProjectIds.remove(project.id);
        }
        projectsPendingDeletion = [];
    }
}

struct ProjectRow: View {
    let project: Project;
    let isSelected: Bool;
    let entryCount: Int;
    let onToggleSelection: () -> Void;
    let onEdit: () -> Void;
    let onDelete: () -> Void;
    let onToggleArchive: () -> Void;
    let onToggleFavorite: () -> Void;
    
    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { isSelected; },
                set: { _ in onToggleSelection(); }
            )) {
                EmptyView();
            }
            .labelsHidden()
            .toggleStyle(.checkbox);
            
            RoundedRectangle(cornerRadius: 3)
                .fill(project.swiftUIColor)
                .frame(width: 10, height: 22)
                .opacity(project.isArchived ? 0.35 : 1);
            
            Button(action: onToggleFavorite) {
                Image(systemName: project.isFavorite ? "star.fill" : "star")
                    .foregroundStyle(project.isFavorite ? Color.accentColor : Color.secondary);
            }
            .buttonStyle(.borderless)
            .fixedSize()
            .help(project.isFavorite ? "Remove from favorites" : "Add to favorites");
            
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1)
                        .foregroundStyle(project.isArchived ? .secondary : .primary);
                    Text(project.hourlyRate > 0 ? "\(DurationFormatter.currency(project.hourlyRate))/hour" : "No rate")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1);
                }
            }
            .buttonStyle(.plain);
            
            Spacer();
            
            Text("\(entryCount) entr\(entryCount == 1 ? "y" : "ies")")
                .font(.caption)
                .foregroundStyle(.secondary);
            
            if project.isArchived {
                Text("Archived")
                    .font(.caption2)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.12))
                    .foregroundStyle(.secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 4));
            }
            
            Menu {
                Button("Edit Project", action: onEdit);
                Divider();
                Button(project.isFavorite ? "Remove from Favorites" : "Add to Favorites", action: onToggleFavorite);
                Button(project.isArchived ? "Unarchive Project" : "Archive Project", action: onToggleArchive);
                Button("Delete Project", role: .destructive, action: onDelete);
            } label: {
                Image(systemName: "ellipsis.circle");
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Project actions");
        }
        .padding(.vertical, 3);
    }
}
