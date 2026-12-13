import Foundation;
import SwiftData;

/// Helpers for the saved task favourites.
///
/// A favourite is identified by the task name and the project it is tracked against,
/// so the same task can be saved once per project.
enum TaskFavorites {
    /// The favourites, sorted by name. Equal names keep the newest first.
    static func sorted(_ favorites: [TaskFavorite]) -> [TaskFavorite] {
        return favorites.sorted { lhs, rhs in
            let comparison = lhs.name.localizedCaseInsensitiveCompare(rhs.name);
            if comparison != .orderedSame {
                return comparison == .orderedAscending;
            }
            return lhs.createdAt > rhs.createdAt;
        };
    }

    /// The favourite for a task name and project, if there is one.
    ///
    /// The name is compared without regard to case and with the surrounding whitespace
    /// removed.
    static func matching(name: String, projectId: UUID?, in favorites: [TaskFavorite]) -> TaskFavorite? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines);
        guard !trimmed.isEmpty else {
            return nil;
        }
        return favorites.first { favorite in
            favorite.name.trimmingCharacters(in: .whitespacesAndNewlines).localizedCaseInsensitiveCompare(trimmed) == .orderedSame
                && favorite.projectId == projectId;
        };
    }

    /// The favourite for a task name and project, in the given list or in the store.
    ///
    /// The store is checked as well, so a favourite that was just saved is never missed
    /// because the list in front of the caller has not caught up yet.
    static func stored(
        name: String,
        projectId: UUID?,
        in favorites: [TaskFavorite],
        context: ModelContext
    ) -> TaskFavorite? {
        if let match = matching(name: name, projectId: projectId, in: favorites) {
            return match;
        }
        return matching(name: name, projectId: projectId, in: allFavorites(in: context));
    }

    /// Saves a favourite, or updates the existing one for the same task and project.
    ///
    /// Returns `nil` when the name is empty — there is nothing worth saving then.
    @discardableResult
    static func save(
        name: String,
        clientId: UUID?,
        projectId: UUID?,
        isBillable: Bool,
        in favorites: [TaskFavorite],
        context: ModelContext
    ) -> TaskFavorite? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines);
        guard !trimmed.isEmpty else {
            return nil;
        }

        if let existing = stored(name: trimmed, projectId: projectId, in: favorites, context: context) {
            existing.name = trimmed;
            existing.clientId = clientId;
            existing.isBillable = isBillable;
            try? context.save();
            return existing;
        }

        let favorite = TaskFavorite(
            name: trimmed,
            clientId: clientId,
            projectId: projectId,
            isBillable: isBillable
        );
        context.insert(favorite);
        try? context.save();
        return favorite;
    }

    /// Deletes the favourite for a task name and project.
    static func remove(name: String, projectId: UUID?, in favorites: [TaskFavorite], context: ModelContext) {
        guard let favorite = stored(name: name, projectId: projectId, in: favorites, context: context) else {
            return;
        }
        context.delete(favorite);
        try? context.save();
    }

    /// Every favourite in the store.
    private static func allFavorites(in context: ModelContext) -> [TaskFavorite] {
        let descriptor = FetchDescriptor<TaskFavorite>();
        return (try? context.fetch(descriptor)) ?? [];
    }
}
