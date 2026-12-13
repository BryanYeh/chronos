import Foundation;

/// Splits a list of projects into the favourites and the rest.
///
/// The order of the incoming list is preserved inside each group, so the caller
/// decides how the projects are sorted before they are split.
enum ProjectOrdering {
    /// The favourite projects and the remaining ones.
    static func favoritesFirst(_ projects: [Project]) -> (favorites: [Project], others: [Project]) {
        var favorites: [Project] = [];
        var others: [Project] = [];
        for project in projects {
            if project.isFavorite {
                favorites.append(project);
            } else {
                others.append(project);
            }
        }
        return (favorites: favorites, others: others);
    }
}
