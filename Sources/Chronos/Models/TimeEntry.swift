import Foundation;
import SwiftData;

@Model
class TimeEntry {
    var id: UUID;
    /// SwiftData forbids a *stored* property named `description` (it clashes with
    /// `CustomStringConvertible`), so the stored value is `taskDescription` and
    /// `description` is exposed as a computed alias.
    var taskDescription: String;
    var startTime: Date;
    var endTime: Date?;
    var projectId: UUID?;
    var tagNames: [String];
    var isBillable: Bool;
    var customHourlyRate: Double?;
    var isInvoiced: Bool;
    
    init(description: String, startTime: Date, endTime: Date? = nil, projectId: UUID? = nil, tagNames: [String] = [], isBillable: Bool = false, customHourlyRate: Double? = nil) {
        self.id = UUID();
        self.taskDescription = description;
        self.startTime = startTime;
        self.endTime = endTime;
        self.projectId = projectId;
        self.tagNames = tagNames;
        self.isBillable = isBillable;
        self.customHourlyRate = customHourlyRate;
        self.isInvoiced = false;
    }
    
    var description: String {
        return taskDescription;
    }
    
    var durationInSeconds: Int {
        let end = endTime ?? Date();
        return Int(end.timeIntervalSince(startTime));
    }
}
