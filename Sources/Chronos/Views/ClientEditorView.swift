import SwiftUI;
import SwiftData;

struct ClientEditorView: View {
    @Bindable var vm: ClientEditorViewModel;
    
    @Environment(\.modelContext) private var modelContext;
    @Environment(\.dismiss) private var dismiss;
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(vm.isEditing ? "Edit Client" : "New Client")
                .font(.title3.bold())
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 14);
            
            Divider();
            
            VStack(alignment: .leading, spacing: 14) {
                labelled("Name") {
                    TextField("Client name", text: $vm.name)
                        .textFieldStyle(.roundedBorder);
                }
                
                labelled("Email") {
                    TextField("name@example.com", text: $vm.email)
                        .textFieldStyle(.roundedBorder);
                }
                
                labelled("Address") {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Street address", text: $vm.address)
                            .textFieldStyle(.roundedBorder);
                        
                        HStack(alignment: .top, spacing: 8) {
                            TextField("City", text: $vm.city)
                                .textFieldStyle(.roundedBorder);
                            
                            TextField("State", text: $vm.state)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80);
                            
                            TextField("ZIP", text: $vm.zip)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 90);
                        }
                    }
                }
                
                labelled("Hourly rate") {
                    HStack(spacing: 8) {
                        TextField("0.00", text: $vm.hourlyRateText)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 100);
                        Text("/ hour")
                            .foregroundStyle(.secondary);
                        Text("Used as the default rate for this client's projects.")
                            .font(.caption)
                            .foregroundStyle(.tertiary);
                    }
                }
                
                if let message = vm.validationMessage {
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
                
                Button(vm.isEditing ? "Save Changes" : "Add Client") {
                    save();
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(!vm.isValid);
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
            try vm.save(into: modelContext);
            dismiss();
        } catch {
            // Validation message is shown in the form.
        }
    }
}
