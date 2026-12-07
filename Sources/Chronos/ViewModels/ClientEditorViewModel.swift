import Foundation;
import SwiftData;
import Observation;

/// Form state for creating or editing a `Client`.
@MainActor
@Observable
final class ClientEditorViewModel {
    var name: String = "";
    var email: String = "";
    var address: String = "";
    var city: String = "";
    var state: String = "";
    var zip: String = "";
    var hourlyRateText: String = "";
    
    private var editedClient: Client?;
    
    var isEditing: Bool {
        return editedClient != nil;
    }
    
    var trimmedName: String {
        return name.trimmingCharacters(in: .whitespacesAndNewlines);
    }
    
    var hourlyRate: Double {
        return Double(hourlyRateText.trimmingCharacters(in: .whitespaces)) ?? 0;
    }
    
    var validationMessage: String? {
        if trimmedName.isEmpty {
            return "A client name is required.";
        }
        if !email.trimmingCharacters(in: .whitespaces).isEmpty {
            let trimmed = email.trimmingCharacters(in: .whitespaces);
            if !trimmed.contains("@") || !trimmed.contains(".") {
                return "Enter a valid email address.";
            }
        }
        if hourlyRate < 0 {
            return "The hourly rate cannot be negative.";
        }
        return nil;
    }
    
    var isValid: Bool {
        return validationMessage == nil;
    }
    
    func beginCreate() {
        editedClient = nil;
        name = "";
        email = "";
        address = "";
        city = "";
        state = "";
        zip = "";
        hourlyRateText = "";
    }
    
    func beginEditing(_ client: Client) {
        editedClient = client;
        name = client.name;
        email = client.email;
        address = client.address;
        city = client.city;
        state = client.state;
        zip = client.zip;
        hourlyRateText = client.hourlyRate > 0 ? String(format: "%.2f", client.hourlyRate) : "";
    }
    
    func save(into context: ModelContext) throws {
        guard isValid else {
            return;
        }
        
        let details = Client(
            name: trimmedName,
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            address: address.trimmingCharacters(in: .whitespacesAndNewlines),
            city: city.trimmingCharacters(in: .whitespacesAndNewlines),
            state: state.trimmingCharacters(in: .whitespacesAndNewlines),
            zip: zip.trimmingCharacters(in: .whitespacesAndNewlines)
        );
        details.hourlyRate = hourlyRate;
        
        if let client = editedClient {
            client.name = details.name;
            client.email = details.email;
            client.address = details.address;
            client.city = details.city;
            client.state = details.state;
            client.zip = details.zip;
            client.hourlyRate = details.hourlyRate;
        } else {
            context.insert(details);
        }
        
        try context.save();
    }
}
