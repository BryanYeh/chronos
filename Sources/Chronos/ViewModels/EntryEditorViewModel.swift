import Foundation;
import SwiftData;
import Observation;

/// Form state for creating or editing a `TimeEntry` by hand.
///
/// The client is not stored on the entry itself — it is derived from the selected
/// project — so the client picker here simply narrows down the project list.
@MainActor
@Observable
final class EntryEditorViewModel {
    enum Mode {
        case create;
        case edit(TimeEntry);
    }
    
    var description: String = "";
    var clientId: UUID?;
    var projectId: UUID?;
    var tags: [String] = [];
    var isBillable: Bool = true;
    var usesCustomRate: Bool = false;
    var customRateText: String = "";
    var startTime: Date = Date();
    var endTime: Date = Date();
    
    private(set) var mode: Mode = .create;
    
    var isEditing: Bool {
        if case .edit = mode {
            return true;
        }
        return false;
    }
    
    var trimmedDescription: String {
        return description.trimmingCharacters(in: .whitespacesAndNewlines);
    }
    
    var customRate: Double? {
        guard usesCustomRate else {
            return nil;
        }
        return Double(customRateText);
    }
    
    var durationSeconds: Int {
        return max(0, Int(endTime.timeIntervalSince(startTime)));
    }
    
    var validationMessage: String? {
        if trimmedDescription.isEmpty {
            return "A description is required.";
        }
        if endTime < startTime {
            return "The end time must be after the start time.";
        }
        if usesCustomRate, let rate = Double(customRateText), rate < 0 {
            return "The hourly rate cannot be negative.";
        }
        if usesCustomRate, customRateText.trimmingCharacters(in: .whitespaces).isEmpty {
            return "Enter an hourly rate or turn off the custom rate.";
        }
        return nil;
    }
    
    var isValid: Bool {
        return validationMessage == nil;
    }
    
    /// Resets the form for a new entry ending now.
    func beginCreate() {
        mode = .create;
        description = "";
        clientId = nil;
        projectId = nil;
        tags = [];
        isBillable = true;
        usesCustomRate = false;
        customRateText = "";
        let now = Date();
        endTime = now;
        startTime = now.addingTimeInterval(-3600);
    }
    
    /// Loads an existing entry into the form.
    func beginEditing(_ entry: TimeEntry, projectClientId: UUID?) {
        mode = .edit(entry);
        description = entry.taskDescription;
        clientId = projectClientId;
        projectId = entry.projectId;
        tags = entry.tagNames;
        isBillable = entry.isBillable;
        usesCustomRate = entry.customHourlyRate != nil;
        customRateText = entry.customHourlyRate.map { String(format: "%.2f", $0) } ?? "";
        startTime = entry.startTime;
        endTime = entry.endTime ?? Date();
    }
    
    /// Persists the form. Creates a new entry or updates the edited one.
    func save(into context: ModelContext) throws {
        guard isValid else {
            return;
        }
        
        switch mode {
        case .create:
            let entry = TimeEntry(
                description: trimmedDescription,
                startTime: startTime,
                endTime: endTime,
                projectId: projectId,
                tagNames: tags,
                isBillable: isBillable,
                customHourlyRate: customRate
            );
            context.insert(entry);
        case .edit(let entry):
            entry.taskDescription = trimmedDescription;
            entry.startTime = startTime;
            entry.endTime = endTime;
            entry.projectId = projectId;
            entry.tagNames = tags;
            entry.isBillable = isBillable;
            entry.customHourlyRate = customRate;
        }
        
        try context.save();
    }
}
