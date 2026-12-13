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
        var city: String = "";
        var state: String = "";
        var zip: String = "";
        
        var isEmpty: Bool {
            return firstName.isEmpty && lastName.isEmpty && company.isEmpty && address.isEmpty && city.isEmpty && state.isEmpty && zip.isEmpty;
        }
    }
    
    var firstName: String = "";
    var lastName: String = "";
    var company: String = "";
    var address: String = "";
    var city: String = "";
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
            city: defaults.string(forKey: Keys.city) ?? "",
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
    
    /// The city, state and ZIP on one line — the street address has its own line,
    /// exactly like the address of a client.
    var locality: String {
        let cityAndState = [saved.city, saved.state]
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: ", ");
        return [cityAndState, saved.zip.trimmingCharacters(in: .whitespaces)]
            .filter { !$0.isEmpty }
            .joined(separator: " ");
    }
    
    /// The details as they appear on an invoice.
    var sender: InvoiceContent.Sender {
        return InvoiceContent.Sender(
            name: fullName,
            company: saved.company.trimmingCharacters(in: .whitespaces),
            address: saved.address.trimmingCharacters(in: .whitespaces),
            city: saved.city.trimmingCharacters(in: .whitespaces),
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
        defaults.set(saved.city, forKey: Keys.city);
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
            city: city,
            state: state,
            zip: zip
        );
    }
    
    private func apply(_ details: Saved) {
        firstName = details.firstName;
        lastName = details.lastName;
        company = details.company;
        address = details.address;
        city = details.city;
        state = details.state;
        zip = details.zip;
    }
    
    private enum Keys {
        static let firstName = "profileFirstName";
        static let lastName = "profileLastName";
        static let company = "profileCompany";
        static let address = "profileAddress";
        static let city = "profileCity";
        static let state = "profileState";
        static let zip = "profileZip";
    }
}
