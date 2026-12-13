import SwiftUI;
import SwiftData;
import AppKit;

struct SettingsScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Client.name) private var clients: [Client];
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \Invoice.issueDate, order: .reverse) private var invoices: [Invoice];
    @Query(sort: \TaskFavorite.createdAt, order: .reverse) private var favoriteTasks: [TaskFavorite];
    
    @State private var isConfirmingReset: Bool = false;
    
    /// The saved task favourites, sorted by name.
    private var favorites: [TaskFavorite] {
        return TaskFavorites.sorted(favoriteTasks);
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                detailsSection(profile: appState.profile)
                manageTagsSection
                manageFavoritesSection
                storageSection
                resetSection
                aboutSection
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading);
        }
        .sheet(isPresented: $isConfirmingReset) {
            ResetDatabaseSheet(summary: resetSummary) {
                appState.resetDatabase();
            }
        }
    }
    
    // MARK: - Your details
    
    private func detailsSection(profile: UserProfile) -> some View {
        @Bindable var profile = profile;
        
        return GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    labelled("First name") {
                        TextField("First name", text: $profile.firstName)
                            .textFieldStyle(.roundedBorder);
                    }
                    
                    labelled("Last name") {
                        TextField("Last name", text: $profile.lastName)
                            .textFieldStyle(.roundedBorder);
                    }
                }
                
                labelled("Company") {
                    TextField("Company", text: $profile.company)
                        .textFieldStyle(.roundedBorder);
                }
                
                labelled("Address") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Street address", text: $profile.address)
                            .textFieldStyle(.roundedBorder);
                        
                        HStack(alignment: .top, spacing: 8) {
                            TextField("City", text: $profile.city)
                                .textFieldStyle(.roundedBorder);
                            
                            TextField("State", text: $profile.state)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80);
                            
                            TextField("ZIP", text: $profile.zip)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 90);
                        }
                    }
                }
                
                HStack(alignment: .bottom, spacing: 12) {
                    if profile.hasUnsavedChanges {
                        Label("Unsaved changes", systemImage: "exclamationmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange);
                    } else {
                        Text("These details appear on the invoices you issue, in place of the app name.")
                            .font(.caption)
                            .foregroundStyle(.tertiary);
                    }
                    
                    Spacer();
                    
                    Button("Revert") {
                        profile.revert();
                    }
                    .disabled(!profile.hasUnsavedChanges);
                    
                    Button("Save") {
                        profile.save();
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!profile.hasUnsavedChanges)
                    .keyboardShortcut(.defaultAction);
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("Your details", systemImage: "person.text.rectangle");
        }
    }
    
    // MARK: - Manage tags
    
    private var manageTagsSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                if allTags.isEmpty {
                    Text("No tags used yet")
                        .font(.callout)
                        .foregroundStyle(.secondary);
                } else {
                    if !visibleTags.isEmpty {
                        Text("In use")
                            .font(.caption)
                            .foregroundStyle(.secondary);
                        
                        ForEach(visibleTags) { tag in
                            tagRow(tag, isHidden: false);
                        }
                    }
                    
                    if !hiddenTags.isEmpty {
                        Text("Hidden from suggestions")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.top, 4);
                        
                        ForEach(hiddenTags) { tag in
                            tagRow(tag, isHidden: true);
                        }
                        
                        Button("Restore all hidden tags") {
                            appState.tags.restoreAll();
                        }
                        .buttonStyle(.link)
                        .padding(.top, 2);
                    }
                }
                
                Text("Hiding a tag removes it from the suggestions. Tags already on past time entries are never changed.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true);
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("Manage Tags", systemImage: "tag");
        }
    }
    
    private func tagRow(_ tag: TagSuggestion, isHidden: Bool) -> some View {
        HStack {
            TagChip(text: tag.name);
            
            Text("\(tag.count) use\(tag.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundStyle(.secondary);
            
            Spacer();
            
            if isHidden {
                Button("Restore") {
                    appState.tags.restore(tag.name);
                }
                .buttonStyle(.link);
            } else {
                Button("Hide") {
                    appState.tags.hide(tag.name);
                }
                .buttonStyle(.link);
            }
        }
    }
    
    private var allTags: [TagSuggestion] {
        return TagHelper.allTags(in: entries);
    }
    
    private var visibleTags: [TagSuggestion] {
        return appState.tags.filter(allTags);
    }
    
    private var hiddenTags: [TagSuggestion] {
        return allTags.filter { appState.tags.isHidden($0.name) };
    }
    
    // MARK: - Manage favorites
    
    private var manageFavoritesSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                if favorites.isEmpty {
                    Text("No favorites yet")
                        .font(.callout)
                        .foregroundStyle(.secondary);
                    
                    Text("Save a task from the Timer to start it again in one click.")
                        .font(.caption)
                        .foregroundStyle(.tertiary);
                } else {
                    ForEach(favorites) { favorite in
                        favoriteRow(favorite);
                    }
                }
                
                Text("A favourite keeps the task name, client, project and billable flag. Tags are not saved.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true);
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("Manage Favorites", systemImage: "star");
        }
    }
    
    /// One saved task: its name, the project and client it belongs to, and its flags.
    private func favoriteRow(_ favorite: TaskFavorite) -> some View {
        HStack(alignment: .top, spacing: 12) {
            TextField("Task name", text: Binding(
                get: { favorite.name; },
                set: { newValue in
                    favorite.name = newValue;
                    try? modelContext.save();
                }
            ))
            .textFieldStyle(.roundedBorder)
            .frame(maxWidth: 260);
            
            VStack(alignment: .leading, spacing: 2) {
                Text(favoriteCaption(for: favorite))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1);
                
                Toggle("Billable", isOn: Binding(
                    get: { favorite.isBillable; },
                    set: { newValue in
                        favorite.isBillable = newValue;
                        try? modelContext.save();
                    }
                ))
                .toggleStyle(.checkbox)
                .font(.caption);
            }
            
            Spacer();
            
            Button("Delete") {
                modelContext.delete(favorite);
                try? modelContext.save();
            }
            .buttonStyle(.link);
        }
    }
    
    /// The project and the client the favourite is tracked against.
    private func favoriteCaption(for favorite: TaskFavorite) -> String {
        guard let project = favorite.resolvedProject(in: projects) else {
            return "No project";
        }
        guard let client = favorite.resolvedClient(in: projects, clients: clients) else {
            return project.name;
        }
        return "\(project.name) · \(client.name)";
    }
    
    // MARK: - Reset
    
    private var resetSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text("Delete every client, project, time entry, invoice and favorite and start again with an empty database. The database file stays where it is.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true);
                
                Button(role: .destructive) {
                    isConfirmingReset = true;
                } label: {
                    Label("Reset Database", systemImage: "trash");
                }
                .disabled(isDatabaseEmpty);
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("Reset", systemImage: "exclamationmark.triangle");
        }
    }
    
    private var isDatabaseEmpty: Bool {
        return entries.isEmpty && clients.isEmpty && projects.isEmpty && invoices.isEmpty && favorites.isEmpty;
    }
    
    private var resetSummary: String {
        var summary: [String] = [];
        if !entries.isEmpty {
            summary.append("\(entries.count) time entr\(entries.count == 1 ? "y" : "ies")");
        }
        if !clients.isEmpty {
            summary.append("\(clients.count) client\(clients.count == 1 ? "" : "s")");
        }
        if !projects.isEmpty {
            summary.append("\(projects.count) project\(projects.count == 1 ? "" : "s")");
        }
        if !invoices.isEmpty {
            summary.append("\(invoices.count) invoice\(invoices.count == 1 ? "" : "s")");
        }
        if !favorites.isEmpty {
            summary.append("\(favorites.count) favorite\(favorites.count == 1 ? "" : "s")");
        }
        return summary.isEmpty ? "Everything has been deleted." : "This permanently deletes \(summary.joined(separator: ", ")). This cannot be undone.";
    }
    
    // MARK: - Storage
    
    private var storageSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Database location")
                        .font(.caption)
                        .foregroundStyle(.secondary);
                    
                    Text(appState.storeURL.path)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .truncationMode(.middle);
                    
                    Text(appState.isUsingCustomLocation
                         ? "Using a custom folder."
                         : "Using the default Application Support folder.")
                        .font(.caption)
                        .foregroundStyle(.tertiary);
                }
                
                HStack(spacing: 10) {
                    Button {
                        appState.changeStorageLocation();
                    } label: {
                        Label("Change Location…", systemImage: "folder");
                    }
                    .buttonStyle(.borderedProminent);
                    
                    Button {
                        appState.resetStorageLocation();
                    } label: {
                        Label("Use Default Location", systemImage: "arrow.uturn.backward");
                    }
                    .buttonStyle(.bordered)
                    .disabled(!appState.isUsingCustomLocation);
                    
                    Button {
                        NSWorkspace.shared.activateFileViewerSelecting([appState.storeURL.deletingLastPathComponent()]);
                    } label: {
                        Label("Reveal in Finder", systemImage: "magnifyingglass");
                    }
                    .buttonStyle(.bordered);
                }
                
                if let message = appState.storageStatusMessage {
                    Label(message, systemImage: "checkmark.circle.fill")
                        .font(.callout)
                        .foregroundStyle(.green);
                }
                
                if let message = appState.storageErrorMessage {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange);
                }
                
                Text("Chronos restarts to move the database, so the store is closed cleanly before its files are relocated. Nothing is lost.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true);
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("Storage", systemImage: "externaldrive");
        }
    }
    
    // MARK: - About
    
    private var aboutSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                LabeledContent("Application") {
                    Text("Chronos \(appVersion)")
                        .monospacedDigit();
                }
                
                LabeledContent("Storage engine") {
                    Text("SwiftData (SQLite)")
                        .foregroundStyle(.secondary);
                }
                
                LabeledContent("Data") {
                    Text("Local only")
                        .foregroundStyle(.secondary);
                }
                
                Text("Chronos never contacts a server. There is no account, no sync and no network access — every time entry stays in the database on this Mac.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true);
            }
            .padding(6)
            .frame(maxWidth: .infinity, alignment: .leading);
        } label: {
            Label("About", systemImage: "info.circle");
        }
    }
    
    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String;
        return version ?? "0.1.0";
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
}
