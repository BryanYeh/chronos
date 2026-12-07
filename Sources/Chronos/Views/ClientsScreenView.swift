import SwiftUI;
import SwiftData;

struct ClientsScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \Client.name) private var clients: [Client];
    @Query(sort: \Project.name) private var projects: [Project];
    
    @State private var editor: ClientEditorViewModel = ClientEditorViewModel();
    @State private var isPresentingEditor: Bool = false;
    @State private var clientsPendingDeletion: [Client] = [];
    @State private var selectedClientIds: Set<UUID> = [];
    @State private var blockedDeletionMessage: String?;
    
    private var deletableSelectedClients: [Client] {
        return clients.filter { selectedClientIds.contains($0.id) };
    }
    
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            
            if clients.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(clients) { client in
                        ClientRow(
                            client: client,
                            projectCount: projectCount(for: client),
                            isSelected: selectedClientIds.contains(client.id),
                            onToggleSelection: {
                                toggleSelection(of: client);
                            },
                            onEdit: {
                                editor.beginEditing(client);
                                isPresentingEditor = true;
                            },
                            onDelete: {
                                clientsPendingDeletion = [client];
                            }
                        );
                    }
                }
                .listStyle(.inset);
            }
        }
        .sheet(isPresented: $isPresentingEditor) {
            ClientEditorView(vm: editor);
        }
        .confirmationDialog(
            clientsPendingDeletion.count > 1 ? "Delete these clients?" : "Delete this client?",
            isPresented: Binding(
                get: { !clientsPendingDeletion.isEmpty; },
                set: { if !$0 { clientsPendingDeletion = []; } }
            ),
            presenting: clientsPendingDeletion
        ) { pending in
            Button(deleteButtonTitle(for: pending.count), role: .destructive) {
                delete(pending);
            }
            Button("Cancel", role: .cancel) { }
        } message: { pending in
            let count = pending.count;
            let projectCount = pending.reduce(0) { $0 + projectCount(for: $1) };
            if projectCount > 0 {
                return Text("\(count) client\(count == 1 ? "" : "s") and \(projectCount) of their projects will be deleted.");
            }
            return Text("\(count) client\(count == 1 ? "" : "s") will be permanently deleted.");
        }
        .alert("Client cannot be deleted", isPresented: Binding(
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
            Text("Clients")
                .font(.title2.bold());
            Spacer();
            
            if !selectedClientIds.isEmpty {
                Text("\(selectedClientIds.count) selected")
                    .font(.callout)
                    .foregroundStyle(.secondary);
                
                Button(role: .destructive) {
                    clientsPendingDeletion = deletableSelectedClients;
                } label: {
                    Label("Delete Selected", systemImage: "trash");
                }
                .disabled(deletableSelectedClients.isEmpty);
                
                Button {
                    selectedClientIds = [];
                } label: {
                    Text("Clear");
                }
                .buttonStyle(.link);
            }
            
            Button {
                editor.beginCreate();
                isPresentingEditor = true;
            } label: {
                Label("Add Client", systemImage: "plus");
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10);
    }
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "person.2")
                .font(.largeTitle)
                .foregroundStyle(.tertiary);
            Text("No clients yet")
                .foregroundStyle(.secondary);
            Text("Clients group your projects and appear on the invoices you issue.")
                .font(.caption)
                .foregroundStyle(.tertiary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
    
    private func deleteButtonTitle(for count: Int) -> String {
        return count > 1 ? "Delete \(count) Clients" : "Delete Client";
    }
    
    // MARK: - Selection
    
    private func toggleSelection(of client: Client) {
        if selectedClientIds.contains(client.id) {
            selectedClientIds.remove(client.id);
        } else {
            selectedClientIds.insert(client.id);
        }
    }
    
    // MARK: - Actions
    
    private func projectCount(for client: Client) -> Int {
        return projects.filter { $0.clientId == client.id }.count;
    }
    
    private func delete(_ pending: [Client]) {
        for client in pending {
            // Projects are unlinked rather than deleted, so their time entries survive.
            for project in projects where project.clientId == client.id {
                project.clientId = nil;
            }
            modelContext.delete(client);
        }
        try? modelContext.save();
        for client in pending {
            selectedClientIds.remove(client.id);
        }
        clientsPendingDeletion = [];
    }
}

struct ClientRow: View {
    let client: Client;
    let projectCount: Int;
    let isSelected: Bool;
    let onToggleSelection: () -> Void;
    let onEdit: () -> Void;
    let onDelete: () -> Void;
    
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
            
            Image(systemName: "person.crop.circle")
                .font(.title2)
                .foregroundStyle(.tertiary);
            
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(client.name)
                        .font(.body.weight(.medium))
                        .lineLimit(1);
                    
                    HStack(spacing: 6) {
                        if client.hourlyRate > 0 {
                            Text("\(DurationFormatter.currency(client.hourlyRate))/hour")
                                .foregroundStyle(Color.accentColor);
                        }
                        if !client.email.isEmpty {
                            Text(client.email);
                        }
                        if !client.addressBlock.isEmpty {
                            Text(client.addressBlock.replacingOccurrences(of: "\n", with: ", "));
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1);
                }
            }
            .buttonStyle(.plain);
            
            Spacer();
            
            Text("\(projectCount) project\(projectCount == 1 ? "" : "s")")
                .font(.caption)
                .foregroundStyle(.secondary);
            
            Menu {
                Button("Edit Client", action: onEdit);
                Divider();
                Button("Delete Client", role: .destructive, action: onDelete);
            } label: {
                Image(systemName: "ellipsis.circle");
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Client actions");
        }
        .padding(.vertical, 3);
    }
}
