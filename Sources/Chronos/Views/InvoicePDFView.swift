import SwiftUI;

/// Typography for the invoice document.
///
/// Helvetica Neue is used throughout — a neutral, professional typeface that renders
/// identically wherever the PDF is opened.
enum InvoiceFont {
    static func title(_ size: CGFloat) -> Font {
        return Font.custom("Helvetica Neue", size: size);
    }
    
    static func body(_ size: CGFloat) -> Font {
        return Font.custom("Helvetica Neue", size: size);
    }
    
    static func label(_ size: CGFloat) -> Font {
        return Font.custom("Helvetica Neue", size: size);
    }
}

/// The styled, single-page invoice document that gets rendered to PDF.
struct InvoicePDFView: View {
    let content: InvoiceContent;
    
    /// Column widths, shared by the header and the rows so both line up exactly.
    private enum Column {
        static let date: CGFloat = 66;
        static let description: CGFloat = 208;
        static let project: CGFloat = 104;
        static let hours: CGFloat = 46;
        static let amount: CGFloat = 74;
        static let spacing: CGFloat = 8;
    }
    
    private var rowHeight: CGFloat {
        return InvoiceLayout.rowHeight(forItemCount: content.items.count);
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer().frame(height: 18);
            billTo
            Spacer().frame(height: 18);
            lineItems
            Spacer().frame(height: 12);
            footer
        }
        .padding(InvoiceLayout.margin)
        .frame(width: InvoiceLayout.pageWidth, height: InvoiceLayout.pageHeight, alignment: .top)
        .background(Color.white);
    }
    
    // MARK: - Header
    
    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("INVOICE")
                    .font(InvoiceFont.title(30).weight(.bold))
                    .tracking(1.5)
                    .foregroundStyle(Color.black);
                
                if !content.sender.lines.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        ForEach(content.sender.lines, id: \.self) { line in
                            Text(line)
                                .font(InvoiceFont.body(9.5))
                                .foregroundStyle(Color.gray);
                        }
                    }
                    .padding(.top, 2);
                }
            }
            
            Spacer(minLength: 16);
            
            VStack(alignment: .trailing, spacing: 6) {
                Text(content.invoiceNumber)
                    .font(InvoiceFont.body(14).weight(.semibold).monospaced())
                    .foregroundStyle(Color.black);
                Text("Issued \(content.issueDate.formatted(date: .long, time: .omitted))")
                    .font(InvoiceFont.body(10))
                    .foregroundStyle(Color.gray);
                Text("Amount due \(content.totalText)")
                    .font(InvoiceFont.body(12).weight(.semibold))
                    .foregroundStyle(Color.black);
            }
        }
        .frame(height: InvoiceLayout.headerHeight, alignment: .top);
    }
    
    // MARK: - Bill to
    
    private var billTo: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("BILL TO")
                .font(InvoiceFont.label(8).weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.gray);
            Text(content.clientName)
                .font(InvoiceFont.body(15).weight(.medium))
                .foregroundStyle(Color.black);
            if !content.clientEmail.isEmpty {
                Text(content.clientEmail)
                    .font(InvoiceFont.body(10))
                    .foregroundStyle(Color.gray);
            }
            if !content.clientAddress.isEmpty {
                Text(content.clientAddress)
                    .font(InvoiceFont.body(10))
                    .foregroundStyle(Color.gray)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true);
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading);
    }
    
    // MARK: - Line items
    
    private var lineItems: some View {
        VStack(spacing: 0) {
            tableHeader;
            
            ForEach(content.items) { item in
                HStack(alignment: .top, spacing: Column.spacing) {
                    Text(item.date.formatted(date: .abbreviated, time: .omitted))
                        .font(InvoiceFont.body(9.5))
                        .foregroundStyle(Color.gray)
                        .lineLimit(1)
                        .frame(width: Column.date, alignment: .leading);
                    
                    Text(item.description)
                        .font(InvoiceFont.body(10.5))
                        .foregroundStyle(Color.black)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .frame(width: Column.description, alignment: .leading);
                    
                    Text(item.projectName)
                        .font(InvoiceFont.body(9.5))
                        .foregroundStyle(Color.gray)
                        .lineLimit(1)
                        .frame(width: Column.project, alignment: .leading);
                    
                    Text(item.hoursText)
                        .font(InvoiceFont.body(10.5).monospacedDigit())
                        .foregroundStyle(Color.black)
                        .frame(width: Column.hours, alignment: .trailing);
                    
                    Text(item.amountText)
                        .font(InvoiceFont.body(10.5).monospacedDigit())
                        .foregroundStyle(Color.black)
                        .frame(width: Column.amount, alignment: .trailing);
                }
                .frame(height: rowHeight, alignment: .top)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Color.black.opacity(0.08))
                        .frame(height: 0.5);
                }
            }
        }
    }
    
    private var tableHeader: some View {
        HStack(spacing: Column.spacing) {
            Text("DATE")
                .frame(width: Column.date, alignment: .leading);
            Text("DESCRIPTION")
                .frame(width: Column.description, alignment: .leading);
            Text("PROJECT")
                .frame(width: Column.project, alignment: .leading);
            Text("HOURS")
                .frame(width: Column.hours, alignment: .trailing);
            Text("AMOUNT")
                .frame(width: Column.amount, alignment: .trailing);
        }
        .font(InvoiceFont.label(8).weight(.semibold))
        .tracking(0.6)
        .foregroundStyle(Color.gray)
        .frame(height: InvoiceLayout.tableHeaderHeight);
    }
    
    // MARK: - Footer
    
    private var footer: some View {
        VStack(alignment: .trailing, spacing: 8) {
            HStack {
                Text("Total")
                    .font(InvoiceFont.body(11).weight(.semibold))
                    .foregroundStyle(Color.black);
                Spacer();
                Text(content.totalText)
                    .font(InvoiceFont.title(17).weight(.bold))
                    .foregroundStyle(Color.black);
            }
            
            Rectangle()
                .fill(Color.black.opacity(0.18))
                .frame(height: 1);
            
            if !content.notes.isEmpty {
                Text(content.notes)
                    .font(InvoiceFont.body(9.5))
                    .foregroundStyle(Color.gray)
                    .lineLimit(InvoiceLayout.maxNotesLines)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading);
            }
        }
        .frame(height: InvoiceLayout.footerHeight(notesLines: content.notesLineCount), alignment: .top);
    }
}

/// Wraps the invoice in a fixed page canvas, scaling it down when needed so that
/// it always renders as a single page.
struct InvoicePDFDocument: View {
    let content: InvoiceContent;
    
    var body: some View {
        InvoicePDFView(content: content)
            .scaleEffect(content.pageScale, anchor: .top)
            .frame(width: InvoiceLayout.pageWidth, height: InvoiceLayout.pageHeight)
            .background(Color.white);
    }
}
