import SwiftUI;
import SwiftData;

struct EntryEditorView: View {
    @Bindable var vm: EntryEditorViewModel;
    let projects: [Project];
    
    @Environment(\.modelContext) private var modelContext;
    @Environment(\.dismiss) private var dismiss;
    @Environment(AppState.self) private var appState;
    
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var allEntries: [TimeEntry];
    @Query(sort: \TaskFavorite.createdAt, order: .reverse) private var favoriteTasks: [TaskFavorite];
    
    private var tagCorpus: [TagSuggestion] {
        return appState.tags.filter(TagHelper.allTags(in: allEntries));
    }
    
    @Query(sort: \Client.name) private var clients: [Client];
    
    /// The saved task favourites, sorted by name.
    private var favorites: [TaskFavorite] {
        return TaskFavorites.sorted(favoriteTasks);
    }
    
    private var availableProjects: [Project] {
        let active = projects.filter { !$0.isArchived };
        guard let clientId = vm.clientId else {
            return active;
        }
        return active.filter { $0.clientId == clientId };
    }
    
    private var selectedProject: Project? {
        guard let projectId = vm.projectId else {
            return nil;
        }
        return projects.first(where: { $0.id == projectId });
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(vm.isEditing ? "Edit Time Entry" : "New Time Entry")
                .font(.title3.bold())
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 14);
            
            Divider();
            
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    labelled("Description") {
                        HStack(spacing: 8) {
                            TextField("What did you work on?", text: $vm.description)
                                .textFieldStyle(.roundedBorder);
                            
                            if !vm.isEditing {
                                Menu {
                                    if favorites.isEmpty {
                                        Text("No favorites yet");
                                    } else {
                                        ForEach(favorites) { favorite in
                                            Button {
                                                apply(favorite);
                                            } label: {
                                                Label(favorite.name, systemImage: "star.fill");
                                            };
                                        }
                                    }
                                } label: {
                                    Label("Favorites", systemImage: "star");
                                }
                                .menuStyle(.borderlessButton)
                                .fixedSize()
                                .disabled(favorites.isEmpty)
                                .help("Fill the form with a saved favorite");
                            }
                        }
                    }
                    
                    HStack(alignment: .top, spacing: 12) {
                        labelled("Client") {
                            Picker("Client", selection: $vm.clientId) {
                                Text("All Clients").tag(Optional<UUID>.none);
                                ForEach(clients) { client in
                                    Text(client.name).tag(Optional(client.id));
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: .infinity);
                        }
                        
                        labelled("Project") {
                            Picker("Project", selection: $vm.projectId) {
                                Text("No Project").tag(Optional<UUID>.none);
                                ForEach(availableProjects) { project in
                                    Text(project.name).tag(Optional(project.id));
                                }
                            }
                            .labelsHidden()
                            .frame(maxWidth: .infinity);
                        }
                    }
                    
                    HStack(alignment: .top, spacing: 12) {
                        labelled("Start") {
                            DatePicker("Start", selection: $vm.startTime, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                                .frame(maxWidth: .infinity);
                        }
                        
                        labelled("End") {
                            DatePicker("End", selection: $vm.endTime, displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                                .frame(maxWidth: .infinity);
                        }
                    }
                    
                    HStack(spacing: 8) {
                        presets;
                        Spacer();
                        Text(DurationFormatter.clock(vm.durationSeconds))
                            .font(.callout.monospacedDigit())
                            .foregroundStyle(.secondary);
                    }
                    
                labelled("Tags") {
                    TagInputView(tags: $vm.tags, corpus: tagCorpus);
                }
                    
                    HStack(alignment: .top, spacing: 12) {
                        labelled("Billing") {
                            Toggle("Billable", isOn: $vm.isBillable)
                                .toggleStyle(.switch)
                                .fixedSize();
                        }
                        
                        labelled("Hourly rate") {
                            HStack(spacing: 8) {
                                Toggle("Custom", isOn: $vm.usesCustomRate)
                                    .toggleStyle(.checkbox)
                                    .fixedSize();
                                TextField(projectRatePlaceholder, text: $vm.customRateText)
                                    .textFieldStyle(.roundedBorder)
                                    .disabled(!vm.usesCustomRate)
                                    .frame(width: 90);
                                Text("/ hour")
                                    .foregroundStyle(.secondary);
                            }
                        }
                    }
                    
                    if let message = vm.validationMessage {
                        Text(message)
                            .font(.caption)
                            .foregroundStyle(.orange);
                    }
                }
                .padding(20);
            }
            
            Divider();
            
            HStack {
                Button("Cancel") {
                    dismiss();
                }
                .keyboardShortcut(.cancelAction);
                
                Spacer();
                
                Button(vm.isEditing ? "Save Changes" : "Add Entry") {
                    save();
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!vm.isValid);
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14);
        }
        .frame(width: 620, height: 520);
    }
    
    private var projectRatePlaceholder: String {
        if let rate = selectedProject?.hourlyRate, rate > 0 {
            return String(format: "%.2f", rate);
        }
        return "0.00";
    }
    
    private var presets: some View {
        Menu("Presets") {
            Button("Last 15 minutes") {
                applyPreset(minutes: 15);
            }
            Button("Last 30 minutes") {
                applyPreset(minutes: 30);
            }
            Button("Last hour") {
                applyPreset(minutes: 60);
            }
            Button("Today 09:00 – 17:00") {
                let calendar = Calendar.current;
                let start = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date();
                let end = calendar.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date();
                vm.startTime = start;
                vm.endTime = end;
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize();
    }
    
    @ViewBuilder
    private func labelled<C: View>(_ title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary);
            content();
        }
    }
    
    private func applyPreset(minutes: Int) {
        let now = Date();
        vm.endTime = now;
        vm.startTime = now.addingTimeInterval(-Double(minutes) * 60);
    }
    
    /// Fills the form with a favourite.
    ///
    /// The times and the tags are left as they are — a favourite does not carry tags.
    private func apply(_ favorite: TaskFavorite) {
        let project = favorite.resolvedProject(in: projects);
        vm.description = favorite.name;
        vm.isBillable = favorite.isBillable;
        vm.clientId = favorite.resolvedClient(in: projects, clients: clients)?.id;
        vm.projectId = project?.id;
    }
    
    private func save() {
        do {
            try vm.save(into: modelContext);
            dismiss();
        } catch {
            // The validation message in the form already describes what is wrong.
        }
    }
}
