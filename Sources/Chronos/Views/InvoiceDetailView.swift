import SwiftUI;
import SwiftData;

struct InvoiceDetailView: View {
    let invoice: Invoice;
    
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Environment(\.dismiss) private var dismiss;
    @Query(sort: \TimeEntry.startTime) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    
    @State private var errorMessage: String?;
    @State private var savedURL: URL?;
    @State private var isConfirmingDelete: Bool = false;
    
    private var content: InvoiceContent {
        return InvoiceContent.make(for: invoice, entries: entries, projects: projects, sender: appState.profile.sender);
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            Divider();
            
            ScrollView {
                HStack(alignment: .top, spacing: 24) {
                    preview
                    
                    VStack(alignment: .leading, spacing: 14) {
                        details;
                        lineItems;
                    }
                    .frame(width: 440, alignment: .leading);
                }
                .padding(20);
            }
            .frame(minHeight: 0, maxHeight: .infinity);
            
            Divider();
            
            footer
        }
        .frame(width: 1000, height: 640)
        .alert("Could not export the invoice", isPresented: Binding(
            get: { errorMessage != nil; },
            set: { if !$0 { errorMessage = nil; } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "");
        }
        .confirmationDialog(
            "Delete this invoice?",
            isPresented: $isConfirmingDelete
        ) {
            Button("Delete Invoice", role: .destructive) {
                delete();
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            let count = invoice.entryIds.count;
            if count > 0 {
                Text("\(invoice.invoiceNumber) will be deleted and \(count) time entr\(count == 1 ? "y" : "ies") will become uninvoiced again.")
            } else {
                Text("\(invoice.invoiceNumber) will be deleted.")
            }
        }
    }
    
    // MARK: - Header
    
    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(invoice.invoiceNumber)
                    .font(.title3.bold());
                Text("Issued \(invoice.issueDate.formatted(date: .long, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            
            Spacer();
            
            Button("Close") {
                dismiss();
            }
            .keyboardShortcut(.cancelAction);
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14);
    }
    
    // MARK: - Preview
    
    private var preview: some View {
        // `scaleEffect` does not change the layout size, so the page is scaled about its
        // top-left corner and then placed into a frame of exactly the scaled size.
        InvoicePDFView(content: content)
            .scaleEffect(0.55, anchor: .topLeading)
            .frame(
                width: InvoiceLayout.pageWidth * 0.55,
                height: InvoiceLayout.pageHeight * 0.55,
                alignment: .topLeading
            )
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.25)))
            .shadow(color: .black.opacity(0.25), radius: 8, y: 3);
    }
    
    // MARK: - Details
    
    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Bill to")
                .font(.caption)
                .foregroundStyle(.secondary);
            Text(invoice.clientName)
                .font(.headline);
            if !invoice.clientEmail.isEmpty {
                Text(invoice.clientEmail)
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            if !invoice.clientAddress.isEmpty {
                Text(invoice.clientAddress)
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            
            Divider()
                .padding(.vertical, 4);
            
            HStack {
                Text("Total");
                Spacer();
                Text(DurationFormatter.currency(invoice.totalAmount))
                    .monospacedDigit();
            }
            .font(.callout);
            
            HStack {
                Text("Entries");
                Spacer();
                Text("\(invoice.entryIds.count)")
                    .monospacedDigit();
            }
            .font(.callout)
            .foregroundStyle(.secondary);
        }
    }
    
    private var lineItems: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Line items")
                .font(.caption)
                .foregroundStyle(.secondary);
            
            if content.items.isEmpty {
                Text("This invoice has no line items.")
                    .font(.caption)
                    .foregroundStyle(.tertiary);
            } else {
                ForEach(content.items) { item in
                    if let entry = entries.first(where: { $0.id == item.id }) {
                        EntryRowContent(
                            entry: entry,
                            project: project(for: entry),
                            now: Date()
                        );
                    }
                }
            }
        }
    }
    
    private func project(for entry: TimeEntry) -> Project? {
        guard let projectId = entry.projectId else {
            return nil;
        }
        return projects.first(where: { $0.id == projectId });
    }
    
    // MARK: - Footer
    
    private var footer: some View {
        HStack {
            Button(role: .destructive) {
                isConfirmingDelete = true;
            } label: {
                Label("Delete Invoice", systemImage: "trash");
            }
            .buttonStyle(.borderless);
            
            Spacer();
            
            if let savedURL = savedURL {
                Text("Saved to \(savedURL.lastPathComponent)")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            
            Button {
                NSWorkspace.shared.activateFileViewerSelecting([savedURL].compactMap { $0 });
            } label: {
                Label("Show in Finder", systemImage: "folder");
            }
            .disabled(savedURL == nil);
            
            Button {
                export();
            } label: {
                Label("Save PDF…", systemImage: "arrow.down.document");
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14);
    }
    
    private func export() {
        let name = InvoicePDFExporter.suggestedFileName(for: invoice.invoiceNumber);
        
        guard let url = InvoicePDFExporter.chooseDestination(suggestedName: name) else {
            return;
        }
        
        do {
            let written = try InvoicePDFExporter.export(content: content, to: url.deletingLastPathComponent(), fileName: url.lastPathComponent);
            savedURL = written;
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
    
    /// Deletes the invoice and releases its entries so they can be invoiced again.
    private func delete() {
        do {
            try Invoice.delete(invoice, entries: entries, in: modelContext);
            dismiss();
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
}
