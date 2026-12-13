import SwiftUI;
import SwiftData;

/// The presentation of a time entry, shared by the entry lists and the invoice detail.
///
/// The interactive controls (select, resume, menu) live in `EntryRow`; this view is the
/// read-only part, so an invoice can show exactly the same details without offering
/// actions that make no sense on a document.
struct EntryRowContent: View {
    let entry: TimeEntry;
    let project: Project?;
    let now: Date;
    var onEdit: (() -> Void)? = nil;
    /// Called when one of the entry's tag chips is clicked.
    var onTagClick: ((String) -> Void)? = nil;
    
    private var duration: Int {
        return entry.duration(asOf: now);
    }
    
    private var rate: Double {
        return entry.customHourlyRate ?? project?.hourlyRate ?? 0;
    }
    
    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(project?.swiftUIColor ?? Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8);
            
            VStack(alignment: .leading, spacing: 2) {
                title;
                
                HStack(spacing: 6) {
                    Text("\(entry.startTime.formatted(date: .omitted, time: .shortened)) – \(entry.endTime?.formatted(date: .omitted, time: .shortened) ?? "running")")
                        .fixedSize();
                    if let project = project {
                        Text("· \(project.name)")
                            .lineLimit(1);
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1);
                
                if !entry.tagNames.isEmpty {
                    FlowLayout(spacing: 4, lineSpacing: 3) {
                        ForEach(entry.tagNames, id: \.self) { tag in
                            TagChip(text: tag, onClick: onTagClick.map { action in
                                { action(tag) };
                            });
                        }
                    }
                }
            }
            
            Spacer();
            
            badges;
            
            if entry.isBillable && rate > 0 {
                Text(DurationFormatter.currency(rate * Double(duration) / 3600.0))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit();
            }
            
            Text(DurationFormatter.clock(duration))
                .font(.callout.monospacedDigit())
                .frame(width: 76, alignment: .trailing);
        }
        .padding(.vertical, 3);
    }
    
    @ViewBuilder
    private var title: some View {
        if let onEdit = onEdit {
            Button(action: onEdit) {
                Text(entry.taskDescription)
                    .lineLimit(1);
            }
            .buttonStyle(.plain);
        } else {
            Text(entry.taskDescription)
                .lineLimit(1);
        }
    }
    
    @ViewBuilder
    private var badges: some View {
        if entry.isBillable {
            Text("Billable")
                .font(.caption2)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.accentColor.opacity(0.15))
                .foregroundStyle(Color.accentColor)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .fixedSize();
        }
        
        if entry.isInvoiced {
            Text("Invoiced")
                .font(.caption2)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.green.opacity(0.15))
                .foregroundStyle(Color.green)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .fixedSize();
        }
    }
}

/// A time entry row with the interactive controls.
struct EntryRow: View {
    let entry: TimeEntry;
    let project: Project?;
    let now: Date;
    let isSelected: Bool;
    let onToggleSelection: () -> Void;
    let onResume: () -> Void;
    let onEdit: () -> Void;
    let onDuplicate: () -> Void;
    let onAddToFavorites: () -> Void;
    let onDelete: () -> Void;
    var onTagClick: ((String) -> Void)? = nil;
    
    var body: some View {
        HStack(spacing: 10) {
            Toggle(isOn: Binding(
                get: { isSelected; },
                set: { _ in onToggleSelection(); }
            )) {
                EmptyView();
            }
            .labelsHidden()
            .toggleStyle(.checkbox);
            
            EntryRowContent(
                entry: entry,
                project: project,
                now: now,
                onEdit: onEdit,
                onTagClick: onTagClick
            );
            
            Button(action: onResume) {
                Image(systemName: entry.endTime == nil ? "stop.fill" : "play.fill");
            }
            .buttonStyle(.borderless)
            .help(entry.endTime == nil ? "Stop this timer" : "Start a new entry with the same details");
            
            Menu {
                Button("Edit Entry", action: onEdit);
                Button("Duplicate", action: onDuplicate);
                Button("Add to Favorites", action: onAddToFavorites);
                Divider();
                Button("Delete Entry", role: .destructive, action: onDelete);
            } label: {
                Image(systemName: "ellipsis.circle");
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Entry actions");
        }
        .padding(.vertical, 3);
    }
}
