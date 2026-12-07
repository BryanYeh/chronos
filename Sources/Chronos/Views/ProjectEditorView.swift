import SwiftUI;
import SwiftData;

struct ProjectEditorView: View {
    @Bindable var vm: ProjectEditorViewModel;
    let clients: [Client];
    let projects: [Project];
    
    @Environment(\.modelContext) private var modelContext;
    @Environment(\.dismiss) private var dismiss;
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(vm.isEditing ? "Edit Project" : "New Project")
                .font(.title3.bold())
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 14);
            
            Divider();
            
            VStack(alignment: .leading, spacing: 14) {
                labelled("Name") {
                    TextField("Project name", text: $vm.name)
                        .textFieldStyle(.roundedBorder);
                }
                
                labelled("Client") {
                    Picker("Client", selection: $vm.clientId) {
                        Text("Select a client").tag(Optional<UUID>.none);
                        ForEach(clients) { client in
                            Text(client.name).tag(Optional(client.id));
                        }
                    }
                    .labelsHidden()
                    .onChange(of: vm.clientId) { _, _ in
                        vm.applyClientRate(from: clients);
                    }
                }
                
                HStack(alignment: .top, spacing: 12) {
                    labelled("Colour") {
                        ColorPicker(selection: $vm.color, supportsOpacity: false) {
                            Text("Colour");
                        }
                        .labelsHidden();
                    }
                    
                    labelled("Hourly rate") {
                        HStack(spacing: 8) {
                            TextField("0.00", text: $vm.hourlyRateText)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 100);
                            Text("/ hour")
                                .foregroundStyle(.secondary);
                        }
                    }
                }
                
                if let message = vm.validationMessage(clients: clients, projects: projects) {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.orange);
                }
            }
            .padding(20);
            
            Divider();
            
            HStack {
                Button("Cancel") {
                    dismiss();
                }
                .keyboardShortcut(.cancelAction);
                
                Spacer();
                
                Button(vm.isEditing ? "Save Changes" : "Add Project") {
                    save();
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!vm.isValid(clients: clients, projects: projects));
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14);
        }
        .frame(width: 480);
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
    
    private func save() {
        do {
            try vm.save(into: modelContext, clients: clients, projects: projects);
            dismiss();
        } catch {
            // Validation message is shown in the form.
        }
    }
}
