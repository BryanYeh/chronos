import Foundation;
import SwiftData;
import SwiftUI;
import Observation;

/// Form state for creating or editing a `Project`.
///
/// A project always belongs to exactly one client and takes its default hourly rate
/// from that client. Names do not have to be unique — different clients can each have a
/// project with the same name.
@MainActor
@Observable
final class ProjectEditorViewModel {
    var name: String = "";
    var color: Color = .accentColor;
    var hourlyRateText: String = "";
    var clientId: UUID?;
    
    private var editedProject: Project?;
    
    var isEditing: Bool {
        return editedProject != nil;
    }
    
    var trimmedName: String {
        return name.trimmingCharacters(in: .whitespacesAndNewlines);
    }
    
    var hourlyRate: Double {
        return Double(hourlyRateText.trimmingCharacters(in: .whitespaces)) ?? 0;
    }
    
    /// The error shown in the form, if any.
    func validationMessage(clients: [Client], projects: [Project]) -> String? {
        if trimmedName.isEmpty {
            return "A project name is required.";
        }
        
        guard clientId != nil else {
            return "Select the client this project belongs to.";
        }
        
        if hourlyRate < 0 {
            return "The hourly rate cannot be negative.";
        }
        
        return nil;
    }
    
    func isValid(clients: [Client], projects: [Project]) -> Bool {
        return validationMessage(clients: clients, projects: projects) == nil;
    }
    
    /// Fills the rate with the selected client's rate.
    ///
    /// Called whenever the client changes, so the rate starts from the client's default
    /// but can still be edited afterwards.
    func applyClientRate(from clients: [Client]) {
        guard let clientId = clientId, let client = clients.first(where: { $0.id == clientId }) else {
            return;
        }
        hourlyRateText = client.hourlyRate > 0 ? String(format: "%.2f", client.hourlyRate) : "";
    }
    
    func beginCreate(clients: [Client]) {
        editedProject = nil;
        name = "";
        color = .accentColor;
        hourlyRateText = "";
        clientId = clients.first?.id;
        applyClientRate(from: clients);
    }
    
    func beginEditing(_ project: Project, clients: [Client]) {
        editedProject = project;
        name = project.name;
        color = Color(hex: project.colorHex);
        hourlyRateText = project.hourlyRate > 0 ? String(format: "%.2f", project.hourlyRate) : "";
        clientId = project.clientId;
    }
    
    func save(into context: ModelContext, clients: [Client], projects: [Project]) throws {
        guard isValid(clients: clients, projects: projects) else {
            return;
        }
        
        let rate = hourlyRate;
        let hex = color.hexString;
        
        if let project = editedProject {
            project.name = trimmedName;
            project.colorHex = hex;
            project.hourlyRate = rate;
            project.clientId = clientId;
        } else {
            let project = Project(
                name: trimmedName,
                colorHex: hex,
                hourlyRate: rate,
                clientId: clientId
            );
            context.insert(project);
        }
        
        try context.save();
    }
}
