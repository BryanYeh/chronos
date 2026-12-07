import AppKit;
import SwiftUI;
import UniformTypeIdentifiers;

enum InvoiceExportError: LocalizedError {
    case renderFailed
    case contextCreationFailed
    
    var errorDescription: String? {
        switch self {
        case .renderFailed:
            return "The invoice could not be rendered to PDF.";
        case .contextCreationFailed:
            return "The PDF context could not be created.";
        }
    }
}

/// Renders an invoice to a PDF file using `ImageRenderer`.
///
/// `ImageRenderer` has no `pdfData()` in this SDK, so the PDF context is created
/// manually and the renderer draws into it.
@MainActor
enum InvoicePDFExporter {
    /// Renders `content` and writes it to `directory`, returning the file URL.
    static func export(content: InvoiceContent, to directory: URL, fileName: String? = nil) throws -> URL {
        let renderer = ImageRenderer(content: InvoicePDFDocument(content: content));
        renderer.proposedSize = ProposedViewSize(
            width: InvoiceLayout.pageWidth,
            height: InvoiceLayout.pageHeight
        );
        
        let name = fileName ?? "Chronos-\(content.invoiceNumber).pdf";
        let url = directory.appendingPathComponent(name);
        
        var mediaBox = CGRect(
            x: 0,
            y: 0,
            width: InvoiceLayout.pageWidth,
            height: InvoiceLayout.pageHeight
        );
        
        guard let consumer = CGDataConsumer(url: url as CFURL) else {
            throw InvoiceExportError.contextCreationFailed;
        }
        guard let pdfContext = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
            throw InvoiceExportError.contextCreationFailed;
        }
        
        // A PDF page must be started before any content is drawn into it.
        pdfContext.beginPDFPage(nil);
        renderer.render { _, draw in
            draw(pdfContext);
        }
        pdfContext.endPDFPage();
        
        pdfContext.closePDF();
        return url;
    }
    
    /// Asks the user where to save the PDF.
    static func chooseDestination(suggestedName: String) -> URL? {
        guard Bundle.main.bundleIdentifier != nil else {
            return nil;
        }
        let panel = NSSavePanel();
        panel.nameFieldStringValue = suggestedName;
        panel.canCreateDirectories = true;
        panel.allowedContentTypes = [.pdf];
        panel.title = "Save Invoice";
        panel.message = "Choose where to save the invoice PDF.";
        panel.isExtensionHidden = false;
        
        guard panel.runModal() == .OK, let url = panel.url else {
            return nil;
        }
        return url;
    }
    
    /// The suggested file name for an invoice.
    static func suggestedFileName(for invoiceNumber: String) -> String {
        return "Chronos-\(invoiceNumber).pdf";
    }
}
