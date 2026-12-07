import SwiftUI;
import SwiftData;

struct InvoiceBuilderView: View {
    let existingInvoices: [Invoice];
    var initialClientId: UUID? = nil;
    var initialDateInterval: DateInterval? = nil;
    var onCreated: (Invoice) -> Void = { _ in };
    
    @Environment(\.modelContext) private var modelContext;
    @Environment(\.dismiss) private var dismiss;
    @Environment(AppState.self) private var appState;
    
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \Client.name) private var clients: [Client];
    
    @State private var model: InvoiceBuilderViewModel = InvoiceBuilderViewModel();
    @State private var errorMessage: String?;
    
    private var eligibleClients: [Client] {
        return model.eligibleClients(clients: clients, entries: entries, projects: projects);
    }
    
    private var eligibleEntries: [TimeEntry] {
        return model.eligibleEntries(entries: entries, projects: projects, clientId: model.clientId);
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            
            Divider();
            
            if eligibleClients.isEmpty {
                emptyState
            } else {
                form
            }
            
            Divider();
            
            footer
        }
        .frame(width: 620, height: 560)
        .onAppear {
            model.beginCreate(
                existingInvoices: existingInvoices,
                clientId: initialClientId,
                dateInterval: initialDateInterval
            );
            if model.clientId == nil, let first = eligibleClients.first {
                model.clientId = first.id;
            }
            model.selectAll(eligibleEntries);
        }
        .alert("Could not create the invoice", isPresented: Binding(
            get: { errorMessage != nil; },
            set: { if !$0 { errorMessage = nil; } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "");
        }
    }
    
    // MARK: - Header
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New Invoice")
                .font(.title3.bold());
            
            Picker("Client", selection: $model.clientId) {
                Text("Select a client").tag(Optional<UUID>.none);
                ForEach(eligibleClients) { client in
                    Text(client.name).tag(Optional(client.id));
                }
            }
            .labelsHidden()
            .onChange(of: model.clientId) { _, _ in
                model.selectAll(eligibleEntries);
            }
            
            HStack(alignment: .top, spacing: 12) {
                labelled("Invoice number") {
                    TextField("Invoice number", text: $model.invoiceNumber)
                        .textFieldStyle(.roundedBorder)
                        .font(.body.monospaced());
                }
                
                labelled("Notes") {
                    TextField("Notes (optional)", text: $model.notes, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(1 ... 3);
                }
            }
            
            labelled("Date range") {
                HStack(spacing: 8) {
                    Picker("Range", selection: $model.dateRange.preset) {
                        ForEach(DateRangePreset.allCases) { preset in
                            Text(preset.rawValue).tag(preset);
                        }
                    }
                    .labelsHidden()
                    .frame(width: 130);
                    
                    if model.dateRange.preset == .custom {
                        DatePicker("From", selection: $model.dateRange.customStart, displayedComponents: .date)
                            .labelsHidden()
                            .frame(width: 115);
                        DatePicker("To", selection: $model.dateRange.customEnd, displayedComponents: .date)
                            .labelsHidden()
                            .frame(width: 115);
                    }
                }
            }
            
            if model.clientId != nil {
                Text(rangeSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 14)
        .onChange(of: model.dateRange.preset) { _, _ in
            model.selectAll(eligibleEntries);
        }
        .onChange(of: model.dateRange.customStart) { _, _ in
            model.selectAll(eligibleEntries);
        }
        .onChange(of: model.dateRange.customEnd) { _, _ in
            model.selectAll(eligibleEntries);
        }
    }
    
    /// Explains how many entries the chosen range covers, so nothing is hidden silently.
    private var rangeSummary: String {
        let total = model.eligibleEntries(entries: entries, projects: projects, clientId: model.clientId, applyRange: false).count;
        let shown = eligibleEntries.count;
        let interval = model.dateRange.dateInterval;
        let rangeText: String;
        if model.dateRange.preset == .all {
            rangeText = "all time";
        } else {
            let formatter = DateFormatter();
            formatter.dateStyle = .medium;
            formatter.timeStyle = .none;
            rangeText = "\(formatter.string(from: interval.start)) – \(formatter.string(from: interval.end.addingTimeInterval(-1)))";
        }
        
        if shown == total {
            return "\(shown) entr\(shown == 1 ? "y" : "ies") in \(rangeText)";
        }
        return "Showing \(shown) of \(total) entr\(total == 1 ? "y" : "ies") in \(rangeText) — widen the range to include more.";
    }
    
    // MARK: - Form
    
    private var form: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Time entries")
                    .font(.headline);
                Spacer();
                Button("Select all") {
                    model.selectAll(eligibleEntries);
                }
                .buttonStyle(.link);
                Button("Select none") {
                    model.selectNone();
                }
                .buttonStyle(.link);
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10);
            
            if eligibleEntries.isEmpty {
                Text("This client has no uninvoiced billable entries.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity);
            } else {
                List {
                    ForEach(eligibleEntries) { entry in
                        Toggle(isOn: Binding(
                            get: { model.selectedEntryIds.contains(entry.id); },
                            set: { isOn in
                                if isOn {
                                    model.selectedEntryIds.insert(entry.id);
                                } else {
                                    model.selectedEntryIds.remove(entry.id);
                                }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.taskDescription)
                                    .lineLimit(1);
                                Text("\(entry.startTime.formatted(date: .abbreviated, time: .shortened)) · \(model.projectName(for: entry, projects: projects))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary);
                            }
                        }
                        .toggleStyle(.checkbox);
                    }
                }
                .listStyle(.inset);
            }
            
            Divider();
            
            VStack(alignment: .leading, spacing: 8) {
                Toggle("Save PDF after creating", isOn: $model.exportToDesktop)
                    .toggleStyle(.checkbox)
                    .fixedSize();
            }
            .padding(20);
        }
    }
    
    // MARK: - Footer
    
    private var footer: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(DurationFormatter.compact(model.totalSeconds(for: eligibleEntries)))
                    .font(.title3.monospacedDigit());
                Text("selected")
                    .font(.caption)
                    .foregroundStyle(.secondary);
            }
            
            Spacer();
            
            Text(DurationFormatter.currency(model.totalAmount(for: eligibleEntries, projects: projects)))
                .font(.title3.weight(.semibold).monospacedDigit());
            
            Button("Cancel") {
                dismiss();
            }
            .keyboardShortcut(.cancelAction);
            
            Button("Create Invoice") {
                create();
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(model.selectedEntryIds.isEmpty || model.clientId == nil);
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14);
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
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text")
                .font(.largeTitle)
                .foregroundStyle(.tertiary);
            Text("Nothing to invoice")
                .font(.headline);
            Text("A client needs at least one finished, billable, uninvoiced entry.")
                .font(.caption)
                .foregroundStyle(.secondary);
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
    
    // MARK: - Actions
    
    private func create() {
        guard let clientId = model.clientId, let client = clients.first(where: { $0.id == clientId }) else {
            return;
        }
        
        do {
            let invoice = try model.createInvoice(
                into: modelContext,
                entries: entries,
                projects: projects,
                client: client,
                existingInvoices: existingInvoices
            );
            
            if model.exportToDesktop {
                let content = InvoiceContent.make(for: invoice, entries: entries, projects: projects, sender: appState.profile.sender);
                let name = InvoicePDFExporter.suggestedFileName(for: invoice.invoiceNumber);
                
                if let destination = InvoicePDFExporter.chooseDestination(suggestedName: name) {
                    let url = try InvoicePDFExporter.export(content: content, to: destination.deletingLastPathComponent(), fileName: destination.lastPathComponent);
                    NSWorkspace.shared.activateFileViewerSelecting([url]);
                }
            }
            
            dismiss();
            
            // The detail sheet belongs to the presenting view, so it can only be
            // presented once this sheet has finished dismissing.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350));
                onCreated(invoice);
            };
        } catch {
            errorMessage = error.localizedDescription;
        }
    }
}
