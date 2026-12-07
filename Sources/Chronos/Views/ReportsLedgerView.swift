import SwiftUI;
import SwiftData;

/// Native `Table` ledger, grouped by day.
///
/// Every column uses the value-based initialiser so that the table's comparator type
/// stays uniform and all columns remain sortable.
struct ReportsLedgerView: View {
    struct Row: Identifiable {
        let id: UUID;
        let dayText: String;
        let description: String;
        let projectName: String;
        let startText: String;
        let tags: [String];
        let durationText: String;
        let amountText: String;
    }
    
    let entries: [TimeEntry];
    let projects: [Project];
    let rate: (TimeEntry) -> Double;
    var onTagClick: ((String) -> Void)? = nil;
    
    private var rows: [Row] {
        let calendar = Calendar.current;
        var result: [Row] = [];
        var currentDay: Date?;
        
        for entry in entries.sorted(by: { $0.startTime > $1.startTime }) {
            let day = calendar.startOfDay(for: entry.startTime);
            let isFirst = currentDay != day;
            currentDay = day;
            
            let projectName: String;
            if let projectId = entry.projectId, let project = projects.first(where: { $0.id == projectId }) {
                projectName = project.name;
            } else {
                projectName = "No project";
            }
            
            let seconds = entry.durationInSeconds;
            let amount = rate(entry) * Double(seconds) / 3600.0;
            
            result.append(Row(
                id: entry.id,
                dayText: isFirst ? day.formatted(date: .abbreviated, time: .omitted) : "",
                description: entry.taskDescription,
                projectName: projectName,
                startText: entry.startTime.formatted(date: .omitted, time: .shortened),
                tags: entry.tagNames,
                durationText: DurationFormatter.clock(seconds),
                amountText: amount > 0 ? DurationFormatter.currency(amount) : "—"
            ));
        }
        
        return result;
    }
    
    var body: some View {
        Table(rows) {
            TableColumn("Day", value: \.dayText)
                .width(min: 90, ideal: 110);
            
            TableColumn("Description", value: \.description)
                .width(min: 160, ideal: 260);
            
            TableColumn("Project", value: \.projectName)
                .width(min: 100, ideal: 150);
            
            TableColumn("Start", value: \.startText)
                .width(min: 70, ideal: 80);
            
            TableColumn("Tags") { row in
                FlowLayout(spacing: 4, lineSpacing: 3) {
                    ForEach(row.tags, id: \.self) { tag in
                        TagChip(text: tag, onClick: onTagClick.map { action in
                            { action(tag) };
                        });
                    }
                }
            }
            .width(min: 80, ideal: 150);
            
            TableColumn("Duration", value: \.durationText)
                .width(min: 70, ideal: 80);
            
            TableColumn("Amount", value: \.amountText)
                .width(min: 70, ideal: 90);
        }
        .tableStyle(.inset(alternatesRowBackgrounds: true));
    }
}
