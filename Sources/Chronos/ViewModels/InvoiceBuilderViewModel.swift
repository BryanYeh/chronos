import Foundation;
import SwiftData;
import Observation;

/// Drives the invoice builder: pick a client, choose which of their uninvoiced
/// billable entries go on the invoice, then create it.
@MainActor
@Observable
final class InvoiceBuilderViewModel {
    var clientId: UUID?;
    var selectedEntryIds: Set<UUID> = [];
    var notes: String = "";
    var exportToDesktop: Bool = true;
    /// The invoice number, pre-filled with the next generated one but editable.
    var invoiceNumber: String = "";
    /// The window of entries that can be invoiced. Starts wide so nothing is hidden.
    var dateRange = DateRangeModel(preset: .all);
    private(set) var errorMessage: String?;
    
    func beginCreate(existingInvoices: [Invoice], clientId: UUID? = nil, dateInterval: DateInterval? = nil) {
        self.clientId = clientId;
        self.selectedEntryIds = [];
        self.notes = "";
        self.exportToDesktop = true;
        self.invoiceNumber = nextInvoiceNumber(issueDate: Date(), existingInvoices: existingInvoices);
        self.errorMessage = nil;
        
        if let dateInterval = dateInterval {
            self.dateRange.apply(interval: dateInterval);
        } else {
            // Start wide: every eligible entry is offered until the range is narrowed.
            self.dateRange.preset = .all;
        }
    }
    
    /// Entries that can be invoiced for a client: finished, billable, not yet invoiced
    /// and belonging to one of the client's projects.
    func eligibleEntries(entries: [TimeEntry], projects: [Project], clientId: UUID?, applyRange: Bool = true) -> [TimeEntry] {
        guard let clientId = clientId else {
            return [];
        }
        let projectIds = Set(projects.filter { $0.clientId == clientId }.map { $0.id });
        let interval = applyRange ? dateRange.dateInterval : nil;
        return entries.filter { entry in
            guard let projectId = entry.projectId, projectIds.contains(projectId) else {
                return false;
            }
            guard entry.isBillable && !entry.isInvoiced && entry.endTime != nil else {
                return false;
            }
            if let interval = interval {
                let entryEnd = entry.endTime ?? entry.startTime;
                guard entry.startTime < interval.end, entryEnd >= interval.start else {
                    return false;
                }
            }
            return true;
        };
    }
    
    /// Clients that actually have something to invoice.
    func eligibleClients(clients: [Client], entries: [TimeEntry], projects: [Project]) -> [Client] {
        return clients.filter { client in
            return !eligibleEntries(entries: entries, projects: projects, clientId: client.id).isEmpty;
        };
    }
    
    func selectAll(_ entries: [TimeEntry]) {
        selectedEntryIds = Set(entries.map { $0.id });
    }
    
    func selectNone() {
        selectedEntryIds = [];
    }
    
    func rate(for entry: TimeEntry, projects: [Project]) -> Double {
        if let custom = entry.customHourlyRate {
            return custom;
        }
        guard let projectId = entry.projectId else {
            return 0;
        }
        return projects.first(where: { $0.id == projectId })?.hourlyRate ?? 0;
    }
    
    func projectName(for entry: TimeEntry, projects: [Project]) -> String {
        guard let projectId = entry.projectId, let project = projects.first(where: { $0.id == projectId }) else {
            return "No project";
        }
        return project.name;
    }
    
    func totalSeconds(for entries: [TimeEntry]) -> Int {
        return entries.filter { selectedEntryIds.contains($0.id) }.reduce(0) { $0 + $1.durationInSeconds };
    }
    
    func totalAmount(for entries: [TimeEntry], projects: [Project]) -> Double {
        return entries
            .filter { selectedEntryIds.contains($0.id) }
            .reduce(0) { $0 + rate(for: $1, projects: projects) * Double($1.durationInSeconds) / 3600.0 };
    }
    
    /// Builds the invoice content for the current selection.
    func content(for entries: [TimeEntry], projects: [Project], client: Client, invoiceNumber: String) -> InvoiceContent {
        let selected = entries.filter { selectedEntryIds.contains($0.id) };
        let items = selected.map { entry in
            InvoiceContent.LineItem(
                id: entry.id,
                date: entry.startTime,
                description: entry.taskDescription,
                projectName: projectName(for: entry, projects: projects),
                durationSeconds: entry.durationInSeconds,
                rate: rate(for: entry, projects: projects)
            );
        };
        
        return InvoiceContent(
            invoiceNumber: invoiceNumber,
            issueDate: Date(),
            clientName: client.name,
            clientEmail: client.email,
            clientAddress: client.addressBlock,
            notes: notes,
            items: items
        );
    }
    
    /// Creates the invoice, marks the included entries as invoiced and saves.
    func createInvoice(
        into context: ModelContext,
        entries: [TimeEntry],
        projects: [Project],
        client: Client,
        existingInvoices: [Invoice]
    ) throws -> Invoice {
        let selected = entries.filter { selectedEntryIds.contains($0.id) };
        guard !selected.isEmpty else {
            throw InvoiceExportError.renderFailed;
        }
        
        let number = invoiceNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nextInvoiceNumber(issueDate: Date(), existingInvoices: existingInvoices)
            : invoiceNumber.trimmingCharacters(in: .whitespacesAndNewlines);
        let content = content(for: entries, projects: projects, client: client, invoiceNumber: number);
        
        let invoice = Invoice(
            invoiceNumber: number,
            clientName: client.name,
            totalAmount: content.total,
            entryIds: selected.map { $0.id },
            clientId: client.id,
            clientEmail: client.email,
            clientAddress: client.addressBlock,
            notes: notes
        );
        
        context.insert(invoice);
        
        for entry in selected {
            entry.isInvoiced = true;
        }
        
        try context.save();
        errorMessage = nil;
        return invoice;
    }
    
    func nextInvoiceNumber(issueDate: Date, existingInvoices: [Invoice]) -> String {
        let calendar = Calendar.current;
        let count = existingInvoices.filter { calendar.isDate($0.issueDate, inSameDayAs: issueDate) }.count;
        return InvoiceNumberGenerator.make(issueDate: issueDate, existingCountOnSameDay: count);
    }
}
