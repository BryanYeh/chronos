import SwiftUI;
import SwiftData;

struct InvoicesScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \Invoice.issueDate, order: .reverse) private var invoices: [Invoice];
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    
    @State private var isPresentingBuilder: Bool = false;
    @State private var selectedInvoice: Invoice?;
    @State private var invoicePendingDeletion: Invoice?;
    @State private var errorMessage: String?;
    @State private var savedNotice: String?;
    @State private var range: DateRangeModel = DateRangeModel();
    
    /// The invoices issued inside the selected date range.
    private var filteredInvoices: [Invoice] {
        let interval = range.dateInterval;
        return invoices.filter { $0.issueDate >= interval.start && $0.issueDate < interval.end };
    }
    
    var body: some View {
        VStack(spacing: 0) {
            toolbar
            
            if invoices.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(filteredInvoices) { invoice in
                        InvoiceRow(
                            invoice: invoice,
                            onShow: {
                                selectedInvoice = invoice;
                            },
                            onSave: {
                                savePDF(for: invoice);
                            },
                            onDelete: {
                                invoicePendingDeletion = invoice;
                            }
                        );
                    }
                }
                .listStyle(.inset);
            }
        }
        .sheet(isPresented: $isPresentingBuilder) {
            InvoiceBuilderView(existingInvoices: invoices, initialDateInterval: range.dateInterval) { invoice in
                selectedInvoice = invoice;
            };
        }
        .sheet(item: $selectedInvoice) { invoice in
            InvoiceDetailView(invoice: invoice);
        }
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
            isPresented: Binding(
                get: { invoicePendingDeletion != nil; },
                set: { if !$0 { invoicePendingDeletion = nil; } }
            ),
            presenting: invoicePendingDeletion
        ) { invoice in
            Button("Delete Invoice", role: .destructive) {
                delete(invoice);
            }
            Button("Cancel", role: .cancel) { }
        } message: { invoice in
            let count = invoice.entryIds.count;
            if count > 0 {
                Text("\(invoice.invoiceNumber) will be deleted and \(count) time entr\(count == 1 ? "y" : "ies") will become uninvoiced again.")
            } else {
                Text("\(invoice.invoiceNumber) will be deleted.")
            }
        }
    }
    
    private var toolbar: some View {
        HStack {
            Text("Invoices")
                .font(.title2.bold());
            Spacer();
            
            Picker("Range", selection: $range.preset) {
                ForEach(DateRangePreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset);
                }
            }
            .labelsHidden()
            .frame(width: 130);
            
            if range.preset == .custom {
                DatePicker("From", selection: $range.customStart, displayedComponents: .date)
                    .labelsHidden()
                    .frame(width: 120);
                DatePicker("To", selection: $range.customEnd, displayedComponents: .date)
                    .labelsHidden()
                    .frame(width: 120);
            }
            
            if let savedNotice = savedNotice {
                Text(savedNotice)
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            Text("\(filteredInvoices.count) invoice\(filteredInvoices.count == 1 ? "" : "s")")
                .font(.callout)
                .foregroundStyle(.secondary);
            Button {
                isPresentingBuilder = true;
            } label: {
                Label("New Invoice", systemImage: "plus");
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10);
    }
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.largeTitle)
                .foregroundStyle(.tertiary);
            Text("No invoices yet")
                .foregroundStyle(.secondary);
            Text("Create an invoice from a client's uninvoiced time entries.")
                .font(.caption)
                .foregroundStyle(.tertiary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
    
    private func savePDF(for invoice: Invoice) {
        let content = InvoiceContent.make(for: invoice, entries: entries, projects: projects, sender: appState.profile.sender);
        let name = InvoicePDFExporter.suggestedFileName(for: invoice.invoiceNumber);
        
        guard let url = InvoicePDFExporter.chooseDestination(suggestedName: name) else {
            return;
        }
        
        do {
            let written = try InvoicePDFExporter.export(content: content, to: url.deletingLastPathComponent(), fileName: url.lastPathComponent);
            savedNotice = "Saved \(written.lastPathComponent)";
            NSWorkspace.shared.activateFileViewerSelecting([written]);
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
    
    /// Deletes an invoice and releases its entries so they can be invoiced again.
    private func delete(_ invoice: Invoice) {
        do {
            try Invoice.delete(invoice, entries: entries, in: modelContext);
        } catch {
            errorMessage = error.localizedDescription;
        }
        invoicePendingDeletion = nil;
    }
}

struct InvoiceRow: View {
    let invoice: Invoice;
    let onShow: () -> Void;
    let onSave: () -> Void;
    let onDelete: () -> Void;
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "doc.text.fill")
                .foregroundStyle(.tint);
            
            Button(action: onShow) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(invoice.invoiceNumber)
                        .font(.body.weight(.medium))
                        .lineLimit(1);
                    Text("\(invoice.clientName) · \(invoice.issueDate.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1);
                }
            }
            .buttonStyle(.plain);
            
            Spacer();
            
            Text("\(invoice.entryIds.count) item\(invoice.entryIds.count == 1 ? "" : "s")")
                .font(.caption)
                .foregroundStyle(.secondary);
            
            Text(DurationFormatter.currency(invoice.totalAmount))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.primary)
                .frame(width: 90, alignment: .trailing);
            
            Menu {
                Button("Show Invoice", action: onShow);
                Button("Save PDF…", action: onSave);
                Divider();
                Button("Delete Invoice", role: .destructive, action: onDelete);
            } label: {
                Label("Actions", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly);
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Invoice actions");
        }
        .padding(.vertical, 3);
    }
}
