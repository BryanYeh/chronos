import Foundation;
import SwiftData;

@Model
class Invoice {
    var id: UUID;
    var invoiceNumber: String;
    var issueDate: Date;
    var clientName: String;
    var totalAmount: Double;
    var entryIds: [UUID];
    /// Snapshot of the client details, so the issued invoice stays accurate even if
    /// the client is later renamed or removed.
    var clientId: UUID?;
    var clientEmail: String = "";
    var clientAddress: String = "";
    var notes: String = "";
    
    init(invoiceNumber: String, clientName: String, totalAmount: Double, entryIds: [UUID], clientId: UUID? = nil, clientEmail: String = "", clientAddress: String = "", notes: String = "") {
        self.id = UUID();
        self.invoiceNumber = invoiceNumber;
        self.issueDate = Date();
        self.clientName = clientName;
        self.totalAmount = totalAmount;
        self.entryIds = entryIds;
        self.clientId = clientId;
        self.clientEmail = clientEmail;
        self.clientAddress = clientAddress;
        self.notes = notes;
    }
}

extension Invoice {
    /// Deletes an invoice and releases the entries it covered, so they can be invoiced
    /// again instead of being stranded as "already invoiced" with no invoice.
    @MainActor
    static func delete(_ invoice: Invoice, entries: [TimeEntry], in context: ModelContext) throws {
        let coveredIds = Set(invoice.entryIds);
        for entry in entries where coveredIds.contains(entry.id) {
            entry.isInvoiced = false;
        }
        
        context.delete(invoice);
        try context.save();
    }
}
