import Foundation;
import SwiftData;

@Model
class Project {
    var id: UUID;
    var name: String;
    var colorHex: String;
    var hourlyRate: Double;
    var clientId: UUID?;
    /// Archived projects stay in the history but are hidden from the pickers.
    var isArchived: Bool = false;
    /// Favourite projects are listed first in the pickers.
    var isFavorite: Bool = false;
    
    init(name: String, colorHex: String = "#000000", hourlyRate: Double = 0.0, clientId: UUID? = nil) {
        self.id = UUID();
        self.name = name;
        self.colorHex = colorHex;
        self.hourlyRate = hourlyRate;
        self.clientId = clientId;
    }
}
