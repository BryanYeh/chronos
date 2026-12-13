import SwiftUI;
import SwiftData;

struct TimerPanel: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \Client.name) private var clients: [Client];
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var allEntries: [TimeEntry];
    
    @State private var description: String = "";
    @State private var selectedClientId: UUID?;
    @State private var selectedProjectId: UUID?;
    @State private var isBillable: Bool = true;
    @State private var tags: [String] = [];
    
    private var timer: TimerViewModel {
        return appState.timer;
    }
    
    /// Every tag in use, offered as autocomplete suggestions.
    private var tagCorpus: [TagSuggestion] {
        return appState.tags.filter(TagHelper.allTags(in: allEntries));
    }
    
    /// Projects that belong to the selected client (all projects when no client is picked).
    private var availableProjects: [Project] {
        let active = projects.filter { !$0.isArchived };
        guard let clientId = selectedClientId else {
            return active;
        }
        return active.filter { $0.clientId == clientId };
    }
    
    /// The favourite projects and the rest, both limited to the selected client.
    private var projectGroups: (favorites: [Project], others: [Project]) {
        return ProjectOrdering.favoritesFirst(availableProjects);
    }
    
    private var favoriteProjects: [Project] {
        return projectGroups.favorites;
    }
    
    private var otherProjects: [Project] {
        return projectGroups.others;
    }
    
    /// The project that is currently picked.
    private var selectedProject: Project? {
        guard let projectId = selectedProjectId else {
            return nil;
        }
        return projects.first(where: { $0.id == projectId });
    }
    
    /// The rate that applies to the selected project.
    private var projectRate: Double {
        guard let projectId = selectedProjectId else {
            return 0;
        }
        return projects.first(where: { $0.id == projectId })?.hourlyRate ?? 0;
    }
    
    var body: some View {
        VStack(spacing: 18) {
            timerDisplay
            formFields
            controls
            shortcutHint
        }
        .padding(24)
        .onChange(of: timer.isRunning) { wasRunning, isRunning in
            // Stopping resets the panel for the next task.
            if wasRunning && !isRunning {
                description = "";
            }
        }
        .onChange(of: selectedProjectId) { _, newValue in
            // Choosing a project switches to the client that owns it.
            if let newValue = newValue, let project = projects.first(where: { $0.id == newValue }) {
                selectedClientId = project.clientId;
            }
        }
        .onChange(of: selectedClientId) { _, newValue in
            // Keep the project selection consistent with the client selection.
            if newValue != nil {
                if let current = selectedProjectId, !availableProjects.contains(where: { $0.id == current }) {
                    selectedProjectId = nil;
                }
            }
        }
    }
    
    /// The shortcut is an in-app menu key equivalent, so it only fires while the
    /// Chronos window is focused.
    private var shortcutHint: some View {
        Text("Press ⌘⇧Space to toggle the timer while Chronos is focused.")
            .font(.caption)
            .foregroundStyle(.tertiary);
    }
    
    private var timerDisplay: some View {
        VStack(spacing: 6) {
            Text(timer.isRunning ? timer.formattedElapsed : "00:00:00")
                .font(.system(size: 64, weight: .light, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(timer.isRunning ? Color.accentColor : Color.primary)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.2), value: timer.elapsedSeconds);
            
            Text(timer.isRunning ? (timer.activeEntry?.description ?? "Running") : (description.isEmpty ? "Ready" : description))
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(1);
        }
        .frame(maxWidth: .infinity);
    }
    
    private var formFields: some View {
        VStack(spacing: 10) {
                TextField("What are you working on?", text: $description)
                    .textFieldStyle(.roundedBorder)
                    .disabled(timer.isRunning);
            
            HStack(spacing: 10) {
                Picker("Client", selection: $selectedClientId) {
                    Text("All Clients").tag(Optional<UUID>.none);
                    ForEach(clients) { client in
                        Text(client.name).tag(Optional(client.id));
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 150)
                .disabled(timer.isRunning);
                
                Picker("Project", selection: $selectedProjectId) {
                    Text("No Project").tag(Optional<UUID>.none);
                    if !favoriteProjects.isEmpty {
                        Section("Favorites") {
                            ForEach(favoriteProjects) { project in
                                Label(project.name, systemImage: "star.fill").tag(Optional(project.id));
                            }
                        }
                    }
                    Section("All Projects") {
                        ForEach(otherProjects) { project in
                            Text(project.name).tag(Optional(project.id));
                        }
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 180)
                .disabled(timer.isRunning);
                
                Button {
                    toggleFavorite();
                } label: {
                    Image(systemName: selectedProject?.isFavorite == true ? "star.fill" : "star");
                }
                .buttonStyle(.borderless)
                .fixedSize()
                .disabled(selectedProject == nil)
                .help(selectedProject?.isFavorite == true ? "Remove from favorites" : "Add to favorites");
                
                TagInputView(tags: $tags, corpus: tagCorpus)
                    .frame(maxWidth: .infinity)
                    .disabled(timer.isRunning)
                    .zIndex(1);
                
                Toggle("Billable", isOn: $isBillable)
                    .toggleStyle(.switch)
                    .fixedSize()
                    .disabled(timer.isRunning);
            }
            
            if projectRate > 0 {
                Text("Rate: \(DurationFormatter.currency(projectRate))/hour")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading);
            }
        }
    }
    
    /// `true` when the timer cannot start because no project is picked.
    private var showsProjectWarning: Bool {
        return !timer.isRunning && selectedProjectId == nil;
    }
    
    // MARK: - Actions
    
    /// Adds the picked project to the favourites, or takes it out again.
    private func toggleFavorite() {
        guard let project = selectedProject else {
            return;
        }
        project.isFavorite.toggle();
        try? modelContext.save();
    }
    
    private var controls: some View {
        HStack(spacing: 12) {
            VStack(spacing: 6) {
                Button {
                    timer.toggle(
                        description: description,
                        projectId: selectedProjectId,
                        tagNames: tags,
                        isBillable: isBillable
                    );
                } label: {
                    Label(timer.isRunning ? "Stop" : "Start", systemImage: timer.isRunning ? "stop.fill" : "play.fill")
                        .frame(maxWidth: .infinity);
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.space, modifiers: .command)
                .disabled(showsProjectWarning);
                
                if showsProjectWarning {
                    Text("Choose a project to start tracking.")
                        .font(.caption)
                        .foregroundStyle(.orange);
                }
            }
            .frame(maxWidth: .infinity);
            
            Button {
                timer.continueLastEntry();
                description = timer.activeEntry?.description ?? description;
                selectedProjectId = timer.activeEntry?.projectId ?? selectedProjectId;
                isBillable = timer.activeEntry?.isBillable ?? isBillable;
                tags = timer.activeEntry?.tagNames ?? [];
            } label: {
                Label("Continue", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(timer.isRunning || timer.lastStoppedEntry == nil);
        }
    }
    
}
