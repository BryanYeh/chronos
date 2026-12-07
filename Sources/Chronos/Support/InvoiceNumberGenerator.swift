import Foundation;

/// Generates invoice numbers in the `INV-YMD-NNNN` format, e.g. `INV-20261206-0001`.
///
/// The date part is the issue date and the sequence restarts every day.
enum InvoiceNumberGenerator {
    static func make(issueDate: Date, existingCountOnSameDay: Int) -> String {
        let formatter = DateFormatter();
        formatter.dateFormat = "yyyyMMdd";
        formatter.locale = Locale(identifier: "en_US_POSIX");
        let datePart = formatter.string(from: issueDate);
        let sequence = existingCountOnSameDay + 1;
        return String(format: "INV-%@-%04d", datePart, sequence);
    }
}
