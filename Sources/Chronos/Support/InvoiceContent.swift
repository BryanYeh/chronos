import Foundation;
import SwiftUI;

/// Everything needed to render an invoice, decoupled from SwiftData so it can be
/// rendered to a PDF or previewed without touching the store.
struct InvoiceContent {
    /// Who issues the invoice.
    struct Sender {
        var name: String = "";
        var company: String = "";
        var address: String = "";
        var city: String = "";
        var state: String = "";
        var zip: String = "";
        
        /// The sender block, one string per line.
        ///
        /// The street address gets a line of its own and the city, state and ZIP
        /// share the line below it, like the address of a client. Without a city
        /// the whole address stays on a single line.
        var lines: [String] {
            var result: [String] = [];
            if !name.isEmpty {
                result.append(name);
            }
            if !company.isEmpty {
                result.append(company);
            }
            
            let street = address.trimmingCharacters(in: .whitespaces);
            let trimmedCity = city.trimmingCharacters(in: .whitespaces);
            let cityAndState = [trimmedCity, state.trimmingCharacters(in: .whitespaces)]
                .filter { !$0.isEmpty }
                .joined(separator: ", ");
            let locality = [cityAndState, zip.trimmingCharacters(in: .whitespaces)]
                .filter { !$0.isEmpty }
                .joined(separator: " ");
            
            if trimmedCity.isEmpty {
                let singleLine = [street, locality]
                    .filter { !$0.isEmpty }
                    .joined(separator: ", ");
                if !singleLine.isEmpty {
                    result.append(singleLine);
                }
            } else {
                if !street.isEmpty {
                    result.append(street);
                }
                if !locality.isEmpty {
                    result.append(locality);
                }
            }
            return result;
        }
    }
    
    struct LineItem: Identifiable {
        let id: UUID;
        let date: Date;
        let description: String;
        let projectName: String;
        let durationSeconds: Int;
        let rate: Double;
        
        var amount: Double {
            return rate * Double(durationSeconds) / 3600.0;
        }
        
        var hoursText: String {
            return String(format: "%.2f", Double(durationSeconds) / 3600.0);
        }
        
        var amountText: String {
            return DurationFormatter.currency(amount);
        }
    }
    
    let invoiceNumber: String;
    let issueDate: Date;
    let clientName: String;
    let clientEmail: String;
    let clientAddress: String;
    let notes: String;
    let items: [LineItem];
    var sender: Sender = Sender();
    
    var subtotal: Double {
        return items.reduce(0) { $0 + $1.amount };
    }
    
    var total: Double {
        return subtotal;
    }
    
    var totalText: String {
        return DurationFormatter.currency(total);
    }
    
    var notesLineCount: Int {
        return InvoiceLayout.notesLineCount(notes);
    }
    
    var pageScale: CGFloat {
        return InvoiceLayout.scale(forItemCount: items.count, notesLines: notesLineCount);
    }
}

extension InvoiceContent {
    /// Rebuilds the renderable content of an invoice from its stored entry ids.
    @MainActor
    static func make(for invoice: Invoice, entries: [TimeEntry], projects: [Project], sender: Sender = Sender()) -> InvoiceContent {
        let entryById = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) });
        let projectById = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) });
        
        let items: [LineItem] = invoice.entryIds.compactMap { entryId in
            guard let entry = entryById[entryId] else {
                return nil;
            }
            let project = entry.projectId.flatMap { projectById[$0] };
            let rate = entry.customHourlyRate ?? project?.hourlyRate ?? 0;
            
            return LineItem(
                id: entry.id,
                date: entry.startTime,
                description: entry.taskDescription,
                projectName: project?.name ?? "No project",
                durationSeconds: entry.durationInSeconds,
                rate: rate
            );
        };
        
        return InvoiceContent(
            invoiceNumber: invoice.invoiceNumber,
            issueDate: invoice.issueDate,
            clientName: invoice.clientName,
            clientEmail: invoice.clientEmail,
            clientAddress: invoice.clientAddress,
            notes: invoice.notes,
            items: items,
            sender: sender
        );
    }
}

/// Page geometry for the invoice document (US Letter at 72 dpi).
enum InvoiceLayout {
    static let pageWidth: CGFloat = 612;
    static let pageHeight: CGFloat = 792;
    static let margin: CGFloat = 44;
    
    static let headerHeight: CGFloat = 132;
    static let tableHeaderHeight: CGFloat = 26;
    static let baseFooterHeight: CGFloat = 64;
    static let notesLineHeight: CGFloat = 12;
    static let maxNotesLines: Int = 8;
    
    /// Line height shrinks as the invoice gets longer, so everything stays on one page.
    /// The taller sizes leave room for a two-line description.
    static func rowHeight(forItemCount count: Int) -> CGFloat {
        switch count {
        case 0...15: return 26;
        case 16...28: return 22;
        case 29...40: return 18;
        case 41...55: return 14;
        default: return 11;
        }
    }
    
    /// How many lines the notes need at the width of the page.
    static func notesLineCount(_ notes: String) -> Int {
        let trimmed = notes.trimmingCharacters(in: .whitespacesAndNewlines);
        guard !trimmed.isEmpty else {
            return 0;
        }
        let charactersPerLine = 92;
        let explicitLines = trimmed.split(separator: "\n", omittingEmptySubsequences: false).count;
        let wrappedLines = (trimmed.count + charactersPerLine - 1) / charactersPerLine;
        return min(maxNotesLines, max(explicitLines, wrappedLines));
    }
    
    static func footerHeight(notesLines: Int) -> CGFloat {
        return baseFooterHeight + CGFloat(notesLines) * notesLineHeight;
    }
    
    static func contentHeight(forItemCount count: Int, notesLines: Int) -> CGFloat {
        return headerHeight + tableHeaderHeight + CGFloat(count) * rowHeight(forItemCount: count) + footerHeight(notesLines: notesLines);
    }
    
    /// Uniform scale applied when the content cannot fit even with the smallest rows.
    ///
    /// There is no lower clamp on the scale: the one-page guarantee wins over legibility,
    /// and the exported PDF stays vector so it can still be zoomed.
    static func scale(forItemCount count: Int, notesLines: Int) -> CGFloat {
        let usableHeight = pageHeight - margin * 2;
        let content = contentHeight(forItemCount: count, notesLines: notesLines);
        guard content > usableHeight else {
            return 1;
        }
        return usableHeight / content;
    }
}
