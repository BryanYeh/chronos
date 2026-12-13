import XCTest;
import SwiftData;
import AppKit;
@testable import Chronos;

final class InvoiceTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 9, _ minute: Int = 0) -> Date {
        var components = DateComponents();
        components.year = year;
        components.month = month;
        components.day = day;
        components.hour = hour;
        components.minute = minute;
        return Calendar.current.date(from: components)!;
    }
    
    private func makeContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true);
        return try ModelContainer(
            for: Client.self,
            Project.self,
            TimeEntry.self,
            Invoice.self,
            configurations: configuration
        );
    }
    
    // MARK: - Numbering
    
    func testInvoiceNumberUsesYearMonthDayAndSequence() {
        let number = InvoiceNumberGenerator.make(issueDate: date(2026, 12, 6), existingCountOnSameDay: 0);
        XCTAssertEqual(number, "INV-20261206-0001");
        
        let second = InvoiceNumberGenerator.make(issueDate: date(2026, 12, 6), existingCountOnSameDay: 1);
        XCTAssertEqual(second, "INV-20261206-0002");
        
        let otherDay = InvoiceNumberGenerator.make(issueDate: date(2026, 12, 7), existingCountOnSameDay: 0);
        XCTAssertEqual(otherDay, "INV-20261207-0001");
    }
    
    @MainActor
    func testNextInvoiceNumberCountsOnlySameDayInvoices() {
        let model = InvoiceBuilderViewModel();
        let issueDate = date(2026, 12, 6);
        
        let sameDay = Invoice(invoiceNumber: "INV-20261206-0001", clientName: "A", totalAmount: 1, entryIds: []);
        sameDay.issueDate = issueDate;
        
        let otherDay = Invoice(invoiceNumber: "INV-20261205-0001", clientName: "A", totalAmount: 1, entryIds: []);
        otherDay.issueDate = date(2026, 12, 5);
        
        let number = model.nextInvoiceNumber(issueDate: issueDate, existingInvoices: [sameDay, otherDay]);
        XCTAssertEqual(number, "INV-20261206-0002");
    }
    
    // MARK: - Eligible entries
    
    @MainActor
    func testOnlyFinishedBillableUninvoicedEntriesAreEligible() {
        let model = InvoiceBuilderViewModel();
        let client = Client(name: "Acme");
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100, clientId: client.id);
        let otherProject = Project(name: "Other", colorHex: "#FFFFFF", hourlyRate: 100);
        
        let finished = TimeEntry(description: "finished", startTime: date(2026, 6, 1, 9), endTime: date(2026, 6, 1, 10), projectId: project.id, tagNames: [], isBillable: true);
        let nonBillable = TimeEntry(description: "non billable", startTime: date(2026, 6, 1, 10), endTime: date(2026, 6, 1, 11), projectId: project.id, tagNames: [], isBillable: false);
        let invoiced = TimeEntry(description: "invoiced", startTime: date(2026, 6, 1, 11), endTime: date(2026, 6, 1, 12), projectId: project.id, tagNames: [], isBillable: true);
        invoiced.isInvoiced = true;
        let running = TimeEntry(description: "running", startTime: date(2026, 6, 1, 12), endTime: nil, projectId: project.id, tagNames: [], isBillable: true);
        let otherClient = TimeEntry(description: "other client", startTime: date(2026, 6, 1, 13), endTime: date(2026, 6, 1, 14), projectId: otherProject.id, tagNames: [], isBillable: true);
        
        let all = [finished, nonBillable, invoiced, running, otherClient];
        let eligible = model.eligibleEntries(entries: all, projects: [project, otherProject], clientId: client.id);
        
        XCTAssertEqual(eligible.count, 1);
        XCTAssertEqual(eligible.first?.taskDescription, "finished");
    }
    
    // MARK: - Creation
    
    @MainActor
    func testCreatingInvoiceMarksEntriesInvoiced() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let client = Client(name: "Acme", email: "billing@acme.test", address: "1 Infinite Loop");
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100, clientId: client.id);
        let entry = TimeEntry(description: "Work", startTime: date(2026, 6, 1, 9), endTime: date(2026, 6, 1, 11), projectId: project.id, tagNames: [], isBillable: true);
        context.insert(client);
        context.insert(project);
        context.insert(entry);
        try context.save();
        
        let model = InvoiceBuilderViewModel();
        model.clientId = client.id;
        model.selectAll(model.eligibleEntries(entries: [entry], projects: [project], clientId: client.id));
        
        let invoice = try model.createInvoice(
            into: context,
            entries: [entry],
            projects: [project],
            client: client,
            existingInvoices: []
        );
        
        XCTAssertTrue(entry.isInvoiced, "The entry should be marked as invoiced");
        XCTAssertEqual(invoice.entryIds, [entry.id]);
        XCTAssertEqual(invoice.totalAmount, 200, accuracy: 0.001);
        XCTAssertEqual(invoice.clientName, "Acme");
        XCTAssertEqual(invoice.clientEmail, "billing@acme.test");
        XCTAssertTrue(invoice.invoiceNumber.hasPrefix("INV-"));
        
        // The entry must not be selectable for a second invoice.
        let eligibleAgain = model.eligibleEntries(entries: [entry], projects: [project], clientId: client.id);
        XCTAssertTrue(eligibleAgain.isEmpty, "Invoiced entries must not be invoiceable twice");
    }
    
    @MainActor
    func testInvoiceContentRebuildsLineItemsFromEntryIds() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 50);
        let entry = TimeEntry(description: "Task", startTime: date(2026, 6, 1, 9), endTime: date(2026, 6, 1, 10), projectId: project.id, tagNames: [], isBillable: true);
        context.insert(project);
        context.insert(entry);
        try context.save();
        
        let invoice = Invoice(invoiceNumber: "INV-20260601-0001", clientName: "Acme", totalAmount: 50, entryIds: [entry.id]);
        
        let content = InvoiceContent.make(for: invoice, entries: [entry], projects: [project]);
        
        XCTAssertEqual(content.items.count, 1);
        XCTAssertEqual(content.items[0].description, "Task");
        XCTAssertEqual(content.items[0].projectName, "Site");
        XCTAssertEqual(content.items[0].amount, 50, accuracy: 0.001);
        XCTAssertEqual(content.total, 50, accuracy: 0.001);
    }
    
    // MARK: - Sender
    
    func testSenderBlockPutsTheCityOnItsOwnLine() {
        let sender = InvoiceContent.Sender(
            name: "Jordan Ellis",
            company: "Ellis Design Studio",
            address: "42 Kingsway",
            city: "San Francisco",
            state: "CA",
            zip: "95014"
        );
        
        XCTAssertEqual(sender.lines, ["Jordan Ellis", "Ellis Design Studio", "42 Kingsway", "San Francisco, CA 95014"]);
    }
    
    func testSenderBlockKeepsTheAddressOnOneLineWithoutACity() {
        let sender = InvoiceContent.Sender(
            name: "Jordan Ellis",
            address: "42 Kingsway",
            state: "CA",
            zip: "95014"
        );
        
        XCTAssertEqual(sender.lines, ["Jordan Ellis", "42 Kingsway, CA 95014"]);
    }
    
    // MARK: - PDF export
    
    @MainActor
    func testPDFExportWritesASinglePagePDF() throws {
        // SwiftUI can only render into a PDF when the process has an application
        // environment, so the test host needs one.
        let application = NSApplication.shared;
        application.setActivationPolicy(.accessory);
        
        let item = InvoiceContent.LineItem(
            id: UUID(),
            date: date(2026, 6, 1),
            description: "Design work",
            projectName: "Site",
            durationSeconds: 3600,
            rate: 125
        );
        let content = InvoiceContent(
            invoiceNumber: "INV-20260601-0001",
            issueDate: date(2026, 6, 1),
            clientName: "Acme Corporation",
            clientEmail: "billing@acme.test",
            clientAddress: "1 Infinite Loop",
            notes: "Thanks for your business.",
            items: [item]
        );
        
        let directory = FileManager.default.temporaryDirectory;
        let url = try InvoicePDFExporter.export(content: content, to: directory, fileName: "chronos-test-invoice.pdf");
        defer { try? FileManager.default.removeItem(at: url); }
        
        let data = try Data(contentsOf: url);
        
        XCTAssertEqual(String(data: data.prefix(5), encoding: .ascii), "%PDF-", "The file should be a PDF");
        XCTAssertGreaterThan(data.count, 2000, "The PDF should contain rendered content");
        
        // The document must be a single page.
        let text = String(decoding: data, as: UTF8.self);
        let pageCount = text.components(separatedBy: "/Type /Page").count - 1;
        let pagesCount = text.components(separatedBy: "/Type /Pages").count - 1;
        XCTAssertEqual(pageCount - pagesCount, 1, "The invoice should render as exactly one page");
        
        // The page box should be US Letter.
        XCTAssertTrue(text.contains("612"), "The page should be 612 points wide");
        XCTAssertTrue(text.contains("792"), "The page should be 792 points tall");
    }
    
    @MainActor
    func testInvoiceBuilderOnlyOffersEntriesInsideTheDateInterval() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let client = Client(name: "Acme");
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100, clientId: client.id);
        let inside = TimeEntry(description: "Inside", startTime: date(2026, 6, 10, 9), endTime: date(2026, 6, 10, 11), projectId: project.id, tagNames: [], isBillable: true);
        let outside = TimeEntry(description: "Outside", startTime: date(2026, 5, 2, 9), endTime: date(2026, 5, 2, 11), projectId: project.id, tagNames: [], isBillable: true);
        context.insert(client);
        context.insert(project);
        context.insert(inside);
        context.insert(outside);
        try context.save();
        
        let model = InvoiceBuilderViewModel();
        let interval = DateInterval(start: date(2026, 6, 10), end: date(2026, 6, 11));
        model.beginCreate(existingInvoices: [], clientId: client.id, dateInterval: interval);
        
        let eligible = model.eligibleEntries(entries: [inside, outside], projects: [project], clientId: client.id);
        
        XCTAssertEqual(eligible.count, 1);
        XCTAssertEqual(eligible.first?.taskDescription, "Inside");
    }
    
    @MainActor
    func testInvoiceBuilderPrefillsTheGeneratedNumber() throws {
        let model = InvoiceBuilderViewModel();
        model.beginCreate(existingInvoices: []);
        
        XCTAssertTrue(model.invoiceNumber.hasPrefix("INV-"));
        XCTAssertEqual(model.invoiceNumber.count, 17, "INV-YYYYMMDD-NNNN");
    }
    
    // MARK: - Deletion
    
    @MainActor
    func testDeletingAnInvoiceReleasesItsEntries() throws {
        let container = try makeContainer();
        let context = container.mainContext;
        
        let client = Client(name: "Acme");
        let project = Project(name: "Site", colorHex: "#FFFFFF", hourlyRate: 100, clientId: client.id);
        let entry = TimeEntry(description: "Work", startTime: date(2026, 6, 1, 9), endTime: date(2026, 6, 1, 11), projectId: project.id, tagNames: [], isBillable: true);
        context.insert(client);
        context.insert(project);
        context.insert(entry);
        try context.save();
        
        let model = InvoiceBuilderViewModel();
        model.clientId = client.id;
        model.selectAll(model.eligibleEntries(entries: [entry], projects: [project], clientId: client.id));
        let invoice = try model.createInvoice(into: context, entries: [entry], projects: [project], client: client, existingInvoices: []);
        XCTAssertTrue(entry.isInvoiced);
        
        try Invoice.delete(invoice, entries: [entry], in: context);
        
        XCTAssertFalse(entry.isInvoiced, "The entry should be invoiceable again");
        let invoices = try context.fetch(FetchDescriptor<Invoice>());
        XCTAssertTrue(invoices.isEmpty, "The invoice should be gone");
    }
    
    // MARK: - Layout
    
    func testLayoutKeepsLongInvoicesOnOnePage() {
        for count in [0, 5, 18, 30, 45, 60, 120] {
            let scale = InvoiceLayout.scale(forItemCount: count, notesLines: 0);
            let height = InvoiceLayout.contentHeight(forItemCount: count, notesLines: 0) * scale;
            XCTAssertLessThanOrEqual(height, InvoiceLayout.pageHeight - InvoiceLayout.margin * 2 + 0.5, "Content should fit on one page for \(count) items");
            XCTAssertGreaterThan(scale, 0, "Scale should stay positive");
        }
    }
    
    func testLayoutAccountsForMultiLineNotes() {
        let withNotes = InvoiceLayout.contentHeight(forItemCount: 5, notesLines: 6);
        let without = InvoiceLayout.contentHeight(forItemCount: 5, notesLines: 0);
        XCTAssertGreaterThan(withNotes, without, "Notes should take up space");
        XCTAssertLessThanOrEqual(withNotes, InvoiceLayout.pageHeight - InvoiceLayout.margin * 2);
    }
    
    func testNotesLineCountEstimatesWrappedLines() {
        XCTAssertEqual(InvoiceLayout.notesLineCount(""), 0);
        XCTAssertEqual(InvoiceLayout.notesLineCount("One line"), 1);
        XCTAssertEqual(InvoiceLayout.notesLineCount("Line one\nLine two"), 2);
        XCTAssertGreaterThan(InvoiceLayout.notesLineCount(String(repeating: "word ", count: 60)), 1);
    }
    
    func testRowHeightShrinksAsItemCountGrows() {
        XCTAssertGreaterThan(InvoiceLayout.rowHeight(forItemCount: 5), InvoiceLayout.rowHeight(forItemCount: 40));
        XCTAssertGreaterThan(InvoiceLayout.rowHeight(forItemCount: 40), InvoiceLayout.rowHeight(forItemCount: 80));
    }
}
