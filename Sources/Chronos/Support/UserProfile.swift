import Foundation;
import Observation;

/// The person's own details, shown on the invoices they issue.
///
/// Stored in `UserDefaults` — this is a local-only app with no account. Changes are
/// only written when `save()` is called, so the invoice preview always reflects the
/// details that were actually saved.
@MainActor
@Observable
final class UserProfile {
    /// The saved details.
    struct Saved: Equatable {
        var firstName: String = "";
        var lastName: String = "";
        var company: String = "";
        var address: String = "";
        var state: String = "";
        var zip: String = "";
        
        var isEmpty: Bool {
            return firstName.isEmpty && lastName.isEmpty && company.isEmpty && address.isEmpty && state.isEmpty && zip.isEmpty;
        }
    }
    
    var firstName: String = "";
    var lastName: String = "";
    var company: String = "";
    var address: String = "";
    var state: String = "";
    var zip: String = "";
    
    private let defaults: UserDefaults;
    private var saved: Saved;
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults;
        let stored = Saved(
            firstName: defaults.string(forKey: Keys.firstName) ?? "",
            lastName: defaults.string(forKey: Keys.lastName) ?? "",
            company: defaults.string(forKey: Keys.company) ?? "",
            address: defaults.string(forKey: Keys.address) ?? "",
            state: defaults.string(forKey: Keys.state) ?? "",
            zip: defaults.string(forKey: Keys.zip) ?? ""
        );
        self.saved = stored;
        self.apply(stored);
    }
    
    /// `true` when the fields differ from what is stored.
    var hasUnsavedChanges: Bool {
        return current != saved;
    }
    
    /// The details as they are currently stored.
    var savedDetails: Saved {
        return saved;
    }
    
    var fullName: String {
        return [saved.firstName, saved.lastName]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ");
    }
    
    var locality: String {
        return [saved.address, saved.state, saved.zip]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ");
    }
    
    /// The details as they appear on an invoice.
    var sender: InvoiceContent.Sender {
        return InvoiceContent.Sender(
            name: fullName,
            company: saved.company.trimmingCharacters(in: .whitespaces),
            address: saved.address.trimmingCharacters(in: .whitespaces),
            state: saved.state.trimmingCharacters(in: .whitespaces),
            zip: saved.zip.trimmingCharacters(in: .whitespaces)
        );
    }
    
    /// Writes the current values to storage.
    func save() {
        saved = current;
        defaults.set(saved.firstName, forKey: Keys.firstName);
        defaults.set(saved.lastName, forKey: Keys.lastName);
        defaults.set(saved.company, forKey: Keys.company);
        defaults.set(saved.address, forKey: Keys.address);
        defaults.set(saved.state, forKey: Keys.state);
        defaults.set(saved.zip, forKey: Keys.zip);
    }
    
    /// Discards the edits and goes back to the stored values.
    func revert() {
        apply(saved);
    }
    
    private var current: Saved {
        return Saved(
            firstName: firstName,
            lastName: lastName,
            company: company,
            address: address,
            state: state,
            zip: zip
        );
    }
    
    private func apply(_ details: Saved) {
        firstName = details.firstName;
        lastName = details.lastName;
        company = details.company;
        address = details.address;
        state = details.state;
        zip = details.zip;
    }
    
    private enum Keys {
        static let firstName = "profileFirstName";
        static let lastName = "profileLastName";
        static let company = "profileCompany";
        static let address = "profileAddress";
        static let state = "profileState";
        static let zip = "profileZip";
    }
}
