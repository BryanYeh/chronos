import Foundation;
import SwiftData;

@Model
class Client {
    var id: UUID;
    var name: String;
    var email: String;
    /// The street line of the address.
    var address: String;
    var city: String = "";
    var state: String = "";
    var zip: String = "";
    /// The default hourly rate for this client's projects.
    var hourlyRate: Double = 0;
    
    init(name: String, email: String = "", address: String = "", city: String = "", state: String = "", zip: String = "") {
        self.id = UUID();
        self.name = name;
        self.email = email;
        self.address = address;
        self.city = city;
        self.state = state;
        self.zip = zip;
    }
    
    /// The address as it appears on an invoice — one line per part.
    var addressBlock: String {
        var lines: [String] = [];
        if !address.isEmpty {
            lines.append(address);
        }
        let cityAndState = [city, state]
            .filter { !$0.isEmpty }
            .joined(separator: ", ");
        let locality = [cityAndState, zip]
            .filter { !$0.isEmpty }
            .joined(separator: " ");
        if !locality.isEmpty {
            lines.append(locality);
        }
        return lines.joined(separator: "\n");
    }
}
