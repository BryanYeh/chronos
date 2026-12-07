import Foundation;
import SwiftUI;
import Observation;

/// The date range presets offered by the reports and invoice filters.
enum DateRangePreset: String, CaseIterable, Identifiable {
    case all = "All time";
    case today = "Today";
    case thisWeek = "This Week";
    case thisMonth = "This Month";
    case lastMonth = "Last Month";
    case custom = "Custom";
    
    var id: String { return rawValue; }
    
    /// The window this preset covers.
    func interval(customStart: Date, customEnd: Date) -> DateInterval {
        let calendar = Calendar.current;
        
        switch self {
        case .all:
            return DateInterval(
                start: Date(timeIntervalSince1970: 0),
                end: Date().addingTimeInterval(366 * 24 * 60 * 60)
            );
        case .today:
            let start = calendar.startOfDay(for: Date());
            return DateInterval(start: start, end: calendar.date(byAdding: .day, value: 1, to: start) ?? Date());
        case .thisWeek:
            let interval = calendar.dateInterval(of: .weekOfYear, for: Date());
            return DateInterval(start: interval?.start ?? calendar.startOfDay(for: Date()), end: interval?.end ?? Date());
        case .thisMonth:
            let interval = calendar.dateInterval(of: .month, for: Date());
            return DateInterval(start: interval?.start ?? calendar.startOfDay(for: Date()), end: interval?.end ?? Date());
        case .lastMonth:
            let reference = calendar.date(byAdding: .month, value: -1, to: Date()) ?? Date();
            let interval = calendar.dateInterval(of: .month, for: reference);
            return DateInterval(start: interval?.start ?? calendar.startOfDay(for: Date()), end: interval?.end ?? Date());
        case .custom:
            let start = calendar.startOfDay(for: customStart);
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: customEnd)) ?? Date();
            return DateInterval(start: start, end: max(start, end));
        }
    }
}

/// Editable date range state, shared by the reports and invoice filters.
@MainActor
@Observable
final class DateRangeModel {
    var preset: DateRangePreset;
    var customStart: Date;
    var customEnd: Date;
    
    init(preset: DateRangePreset = .thisWeek) {
        self.preset = preset;
        self.customStart = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date();
        self.customEnd = Date();
    }
    
    var dateInterval: DateInterval {
        return preset.interval(customStart: customStart, customEnd: customEnd);
    }
    
    /// Adopts an existing window, e.g. the range used by the reports screen.
    func apply(interval: DateInterval) {
        preset = .custom;
        customStart = interval.start;
        customEnd = interval.end.addingTimeInterval(-1);
    }
}
