import Foundation;
import SwiftData;

/// A saved task preset.
///
/// It keeps the task name, the client, the project and the billable flag, so recurring
/// work can be started again in one click.
@Model
class TaskFavorite {
    var id: UUID;
    /// The task name that is restored into the description field.
    var name: String;
    /// The client the task belongs to. The project's client wins when there is a project.
    var clientId: UUID?;
    /// The project the task is tracked against.
    var projectId: UUID?;
    /// Whether the entry is billable.
    var isBillable: Bool;
    /// When the favourite was added — breaks ties when two favourites share a name.
    var createdAt: Date;
    
    init(name: String, clientId: UUID? = nil, projectId: UUID? = nil, isBillable: Bool = true, createdAt: Date = Date()) {
        self.id = UUID();
        self.name = name;
        self.clientId = clientId;
        self.projectId = projectId;
        self.isBillable = isBillable;
        self.createdAt = createdAt;
    }
}

extension TaskFavorite {
    /// The project, when it still exists and has not been archived.
    func resolvedProject(in projects: [Project]) -> Project? {
        guard let projectId = projectId else { return nil; }
        guard let project = projects.first(where: { $0.id == projectId }) else { return nil; }
        return project.isArchived ? nil : project;
    }
    
    /// The client: the project's client when the project is still there, otherwise the client
    /// that was stored with the favourite.
    func resolvedClient(in projects: [Project], clients: [Client]) -> Client? {
        if let project = resolvedProject(in: projects) {
            return clients.first(where: { $0.id == project.clientId });
        }
        guard let clientId = clientId else { return nil; }
        return clients.first(where: { $0.id == clientId });
    }
}
