import SwiftUI;

/// Confirmation for wiping the database.
///
/// Because the action cannot be undone, the destructive button stays disabled until
/// "RESET" has been typed.
struct ResetDatabaseSheet: View {
    let summary: String;
    let onConfirm: () -> Void;
    
    @Environment(\.dismiss) private var dismiss;
    @State private var confirmationText: String = "";
    
    private var isConfirmed: Bool {
        return confirmationText.trimmingCharacters(in: .whitespaces) == "RESET";
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Reset the database?")
                .font(.title3.bold());
            
            Text(summary)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true);
            
            TextField("Type RESET to confirm", text: $confirmationText)
                .textFieldStyle(.roundedBorder);
            
            HStack {
                Button("Cancel") {
                    dismiss();
                }
                .keyboardShortcut(.cancelAction);
                
                Spacer();
                
                Button("Delete Everything", role: .destructive) {
                    onConfirm();
                    dismiss();
                }
                .disabled(!isConfirmed)
                .keyboardShortcut(.defaultAction);
            }
        }
        .padding(20)
        .frame(width: 440);
    }
}
