import SwiftUI;
import Charts;

struct DailyActivityChart: View {
    let points: [ReportsViewModel.DailyPoint];
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily Activity")
                .font(.headline);
            
            if points.isEmpty {
                emptyState;
            } else {
                Chart(points) { point in
                    BarMark(
                        x: .value("Day", point.date, unit: .day),
                        y: .value("Hours", point.hours)
                    )
                    .foregroundStyle(Color.accentColor.gradient)
                    .cornerRadius(3);
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine();
                        AxisValueLabel {
                            if let hours = value.as(Double.self) {
                                Text(String(format: "%.1fh", hours));
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 7)) { value in
                        AxisValueLabel(format: .dateTime.weekday(.narrow));
                    }
                }
            }
        }
        .padding(14)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10));
    }
    
    private var emptyState: some View {
        VStack {
            Spacer();
            Text("No activity in this period")
                .foregroundStyle(.secondary);
            Spacer();
        }
        .frame(maxWidth: .infinity);
    }
}

struct ProjectDistributionChart: View {
    let slices: [ReportsViewModel.ProjectSlice];
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Time Distribution")
                .font(.headline);
            
            if slices.isEmpty {
                VStack {
                    Spacer();
                    Text("No time tracked")
                        .foregroundStyle(.secondary);
                    Spacer();
                }
                .frame(maxWidth: .infinity);
            } else {
                HStack(spacing: 16) {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Time", slice.seconds),
                            innerRadius: .ratio(0.62),
                            angularInset: 1.5
                        )
                        .cornerRadius(4)
                        .foregroundStyle(slice.color);
                    }
                    .chartLegend(.hidden)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(slices) { slice in
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(slice.color)
                                    .frame(width: 8, height: 8);
                                Text(slice.name)
                                    .lineLimit(1);
                                Text(DurationFormatter.compact(slice.seconds))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit();
                            }
                            .font(.caption);
                        }
                    }
                    .frame(maxWidth: 170, alignment: .leading);
                }
            }
        }
        .padding(14)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10));
    }
}
