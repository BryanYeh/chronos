import SwiftUI;
import SwiftData;
import Charts;

struct ReportsScreenView: View {
    @Environment(AppState.self) private var appState;
    @Environment(\.modelContext) private var modelContext;
    @Query(sort: \TimeEntry.startTime, order: .reverse) private var entries: [TimeEntry];
    @Query(sort: \Project.name) private var projects: [Project];
    @Query(sort: \Client.name) private var clients: [Client];
    @Query(sort: \Invoice.issueDate, order: .reverse) private var invoices: [Invoice];
    
    @State private var model: ReportsViewModel = ReportsViewModel();
    @State private var isPresentingBuilder: Bool = false;
    
    private var allTags: [String] {
        return appState.tags.filter(model.allTags(in: entries)).map { $0.name };
    }
    
    private var filteredEntries: [TimeEntry] {
        return model.filter(entries: entries, projects: projects);
    }
    
    private var metrics: ReportsViewModel.Metrics {
        return model.metrics(for: filteredEntries, projects: projects);
    }
    
    var body: some View {
        VStack(spacing: 0) {
            controlBar
            Divider();
            
            VStack(spacing: 18) {
                kpiGrid
                chartsRow
            }
            .padding(18);
            
            Divider();
            
            // The ledger fills the remaining window and scrolls on its own,
            // the same way the timer's entry list does.
            VStack(alignment: .leading, spacing: 0) {
                Text("Ledger")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 8);
                
                ReportsLedgerView(
                    entries: filteredEntries,
                    projects: projects,
                    rate: { entry in model.rate(for: entry, projects: projects) },
                    onTagClick: { tag in
                        model.selectedTag = tag;
                    }
                )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity);
        }
        .sheet(isPresented: $isPresentingBuilder) {
            InvoiceBuilderView(
                existingInvoices: invoices,
                initialClientId: model.clientId,
                initialDateInterval: model.dateInterval
            );
        }
    }
    
    // MARK: - Control bar
    
    private var controlBar: some View {
        HStack(spacing: 12) {
            Picker("Range", selection: $model.rangePreset) {
                ForEach(ReportsViewModel.RangePreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset);
                }
            }
            .labelsHidden()
            .frame(width: 120);
            
            if model.rangePreset == .custom {
                DatePicker("From", selection: $model.customStart, displayedComponents: .date)
                    .labelsHidden()
                    .frame(width: 130);
                DatePicker("To", selection: $model.customEnd, displayedComponents: .date)
                    .labelsHidden()
                    .frame(width: 130);
            }
            
            Picker("Client", selection: $model.clientId) {
                Text("All Clients").tag(Optional<UUID>.none);
                ForEach(clients) { client in
                    Text(client.name).tag(Optional(client.id));
                }
            }
            .labelsHidden()
            .frame(width: 150);
            
            Picker("Tag", selection: $model.selectedTag) {
                Text("All Tags").tag(Optional<String>.none);
                ForEach(allTags, id: \.self) { tag in
                    Text(tag).tag(Optional(tag));
                }
            }
            .labelsHidden()
            .frame(width: 140);
            
            Picker("Project", selection: $model.projectId) {
                Text("All Projects").tag(Optional<UUID>.none);
                ForEach(model.availableProjects(in: projects)) { project in
                    Text(project.name).tag(Optional(project.id));
                }
            }
            .labelsHidden()
            .frame(width: 170);
            
            Toggle("Billable", isOn: $model.billableOnly)
                .toggleStyle(.checkbox)
                .fixedSize();
            
            Toggle("Uninvoiced", isOn: $model.uninvoicedOnly)
                .toggleStyle(.checkbox)
                .fixedSize();
            
            TextField("Search", text: $model.searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 160);
            
            Button {
                isPresentingBuilder = true;
            } label: {
                Label("Create Invoice", systemImage: "doc.badge.plus");
            }
            .disabled(model.clientId == nil)
            .help(model.clientId == nil ? "Choose a client to invoice" : "Create an invoice from this client's entries in the selected range");
            
            Spacer();
            
            Text("\(filteredEntries.count) entr\(filteredEntries.count == 1 ? "y" : "ies")")
                .font(.callout)
                .foregroundStyle(.secondary);
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10);
    }
    
    // MARK: - KPI dashboard
    
    private var kpiGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160, maximum: 260), spacing: 12)], spacing: 12) {
            KPICard(
                title: "Total Time",
                value: DurationFormatter.compact(metrics.totalSeconds),
                detail: model.dateIntervalDescription
            );
            KPICard(
                title: "Billable Time",
                value: DurationFormatter.compact(metrics.billableSeconds),
                detail: "\(Int((metrics.billableRatio * 100).rounded()))% of total",
                tint: .accentColor
            );
            KPICard(
                title: "Non-Billable",
                value: DurationFormatter.compact(metrics.nonBillableSeconds),
                detail: "\(Int(((1 - metrics.billableRatio) * 100).rounded()))% of total"
            );
            KPICard(
                title: "Total Earnings",
                value: DurationFormatter.currency(metrics.totalEarnings),
                detail: "billable value",
                tint: .green
            );
            KPICard(
                title: "Unbilled",
                value: DurationFormatter.currency(metrics.unbilledEarnings),
                detail: "not yet invoiced",
                tint: .orange
            );
        }
    }
    
    // MARK: - Charts
    
    private var chartsRow: some View {
        HStack(alignment: .top, spacing: 14) {
            DailyActivityChart(points: model.dailyActivity(for: filteredEntries))
                .frame(maxWidth: .infinity);
            
            ProjectDistributionChart(slices: model.projectDistribution(for: filteredEntries, projects: projects))
                .frame(maxWidth: .infinity);
        }
        .frame(height: 260);
    }
}

extension ReportsViewModel {
    var dateIntervalDescription: String {
        let interval = dateInterval;
        let formatter = DateFormatter();
        formatter.dateStyle = .medium;
        formatter.timeStyle = .none;
        return "\(formatter.string(from: interval.start)) – \(formatter.string(from: interval.end.addingTimeInterval(-1)))";
    }
}

struct KPICard: View {
    let title: String;
    let value: String;
    let detail: String;
    var tint: Color = .primary;
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary);
            
            Text(value)
                .font(.system(size: 24, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7);
            
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(1);
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10));
    }
}
