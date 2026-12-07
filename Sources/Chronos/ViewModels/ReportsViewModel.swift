import Foundation;
import SwiftData;
import SwiftUI;
import Observation;

/// Filter state and derived metrics for the reporting module.
@MainActor
@Observable
final class ReportsViewModel {
    /// The shared range presets — the invoice filter uses the same options.
    typealias RangePreset = DateRangePreset;
    
    /// Summary numbers for the KPI dashboard.
    struct Metrics {
        var totalSeconds: Int = 0;
        var billableSeconds: Int = 0;
        var nonBillableSeconds: Int = 0;
        var totalEarnings: Double = 0;
        var unbilledEarnings: Double = 0;
        
        var billableRatio: Double {
            guard totalSeconds > 0 else {
                return 0;
            }
            return Double(billableSeconds) / Double(totalSeconds);
        }
    }
    
    /// One bar in the daily activity chart.
    struct DailyPoint: Identifiable {
        let date: Date;
        let seconds: Int;
        
        var id: Date { return date; }
        
        var hours: Double {
            return Double(seconds) / 3600.0;
        }
    }
    
    /// One wedge in the project distribution chart.
    struct ProjectSlice: Identifiable {
        let id: String;
        let name: String;
        let seconds: Int;
        let color: Color;
    }
    
    var rangePreset: RangePreset = .thisWeek;
    var customStart: Date = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date();
    var customEnd: Date = Date();
    var clientId: UUID?;
    var projectId: UUID?;
    var billableOnly: Bool = false;
    var uninvoicedOnly: Bool = false;
    /// Searches both the description and the tags.
    var searchText: String = "";
    /// When set, only entries carrying this tag are included.
    var selectedTag: String?;
    
    private var calendar: Calendar {
        return Calendar.current;
    }
    
    /// The date window the report covers.
    var dateInterval: DateInterval {
        return rangePreset.interval(customStart: customStart, customEnd: customEnd);
    }
    
    /// The projects available for the project filter, narrowed by the client filter.
    func availableProjects(in projects: [Project]) -> [Project] {
        let active = projects.filter { !$0.isArchived };
        guard let clientId = clientId else {
            return active;
        }
        return active.filter { $0.clientId == clientId };
    }
    
    /// Applies every active filter to the entry list.
    func filter(entries: [TimeEntry], projects: [Project]) -> [TimeEntry] {
        let interval = dateInterval;
        let projectById = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) });
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines);
        
        return entries.filter { entry in
            let entryEnd = entry.endTime ?? Date();
            guard entry.startTime < interval.end, entryEnd >= interval.start else {
                return false;
            }
            
            if let clientId = clientId {
                guard let projectId = entry.projectId, projectById[projectId]?.clientId == clientId else {
                    return false;
                }
            }
            
            if let projectId = projectId, entry.projectId != projectId {
                return false;
            }
            
            if billableOnly, !entry.isBillable {
                return false;
            }
            
            if uninvoicedOnly, entry.isInvoiced {
                return false;
            }
            
            if let selectedTag = selectedTag, !entry.tagNames.contains(selectedTag) {
                return false;
            }
            
            if !query.isEmpty {
                let matchesDescription = entry.taskDescription.localizedCaseInsensitiveContains(query);
                let matchesTag = entry.tagNames.contains { $0.localizedCaseInsensitiveContains(query) };
                if !matchesDescription && !matchesTag {
                    return false;
                }
            }
            
            return true;
        };
    }
    
    /// Every tag in use, for the tag filter.
    func allTags(in entries: [TimeEntry]) -> [TagSuggestion] {
        return TagHelper.allTags(in: entries);
    }
    
    /// The rate that applies to an entry: its own override, else the project rate.
    func rate(for entry: TimeEntry, projects: [Project]) -> Double {
        if let custom = entry.customHourlyRate {
            return custom;
        }
        guard let projectId = entry.projectId else {
            return 0;
        }
        return projects.first(where: { $0.id == projectId })?.hourlyRate ?? 0;
    }
    
    func metrics(for entries: [TimeEntry], projects: [Project]) -> Metrics {
        var metrics = Metrics();
        for entry in entries {
            let seconds = entry.durationInSeconds;
            let rate = rate(for: entry, projects: projects);
            let earnings = rate * Double(seconds) / 3600.0;
            
            metrics.totalSeconds += seconds;
            metrics.totalEarnings += earnings;
            
            if entry.isBillable {
                metrics.billableSeconds += seconds;
                if !entry.isInvoiced {
                    metrics.unbilledEarnings += earnings;
                }
            } else {
                metrics.nonBillableSeconds += seconds;
            }
        }
        return metrics;
    }
    
    /// Time tracked per day across the selected range, including days with no activity.
    func dailyActivity(for entries: [TimeEntry]) -> [DailyPoint] {
        let interval = dateInterval;
        var totals: [Date: Int] = [:];
        
        for entry in entries {
            var day = calendar.startOfDay(for: entry.startTime);
            let lastDay = calendar.startOfDay(for: entry.endTime ?? entry.startTime);
            
            // Spread the duration across the days it covers.
            while day <= lastDay {
                if day >= interval.start && day < interval.end {
                    let dayEnd = calendar.date(byAdding: .day, value: 1, to: day) ?? day;
                    let entryEnd = entry.endTime ?? Date();
                    let overlapStart = max(day, entry.startTime);
                    let overlapEnd = min(dayEnd, entryEnd);
                    if overlapEnd > overlapStart {
                        totals[day, default: 0] += Int(overlapEnd.timeIntervalSince(overlapStart));
                    }
                }
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
                    break;
                }
                day = next;
            }
        }
        
        // One bar per day in the range, so gaps stay visible.
        var points: [DailyPoint] = [];
        var day = interval.start;
        while day < interval.end {
            points.append(DailyPoint(date: day, seconds: totals[day] ?? 0));
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else {
                break;
            }
            day = next;
        }
        return points;
    }
    
    /// Time distribution per project for the donut chart.
    func projectDistribution(for entries: [TimeEntry], projects: [Project]) -> [ProjectSlice] {
        var totals: [UUID: Int] = [:];
        var loose: Int = 0;
        
        for entry in entries {
            guard let projectId = entry.projectId else {
                loose += entry.durationInSeconds;
                continue;
            }
            totals[projectId, default: 0] += entry.durationInSeconds;
        }
        
        var slices: [ProjectSlice] = totals.compactMap { projectId, seconds in
            guard let project = projects.first(where: { $0.id == projectId }) else {
                return nil;
            }
            return ProjectSlice(id: projectId.uuidString, name: project.name, seconds: seconds, color: project.swiftUIColor);
        };
        
        if loose > 0 {
            slices.append(ProjectSlice(id: "no-project", name: "No project", seconds: loose, color: .secondary.opacity(0.4)));
        }
        
        return slices.sorted { $0.seconds > $1.seconds };
    }
}
