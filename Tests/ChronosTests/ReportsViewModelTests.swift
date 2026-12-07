import XCTest;
import SwiftData;
@testable import Chronos;

/// Unit tests for the reporting logic: filters, KPI metrics and the daily chart data.
final class ReportsViewModelTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        var components = DateComponents();
        components.year = year;
        components.month = month;
        components.day = day;
        components.hour = hour;
        components.minute = minute;
        return Calendar.current.date(from: components)!;
    }
    
    private func entry(
        _ description: String,
        start: Date,
        end: Date,
        projectId: UUID? = nil,
        billable: Bool = false,
        invoiced: Bool = false,
        rate: Double? = nil
    ) -> TimeEntry {
        let entry = TimeEntry(
            description: description,
            startTime: start,
            endTime: end,
            projectId: projectId,
            tagNames: [],
            isBillable: billable,
            customHourlyRate: rate
        );
        entry.isInvoiced = invoiced;
        return entry;
    }
    
    // MARK: - Metrics
    
    @MainActor
    func testMetricsSplitBillableAndNonBillableTime() {
        let model = ReportsViewModel();
        let project = Project(name: "Site", colorHex: "#FF0000", hourlyRate: 100);
        let entries = [
            entry("billable", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 11), projectId: project.id, billable: true),
            entry("non billable", start: date(2026, 6, 1, 11), end: date(2026, 6, 1, 12), projectId: project.id, billable: false)
        ];
        
        let metrics = model.metrics(for: entries, projects: [project]);
        
        XCTAssertEqual(metrics.totalSeconds, 10800);
        XCTAssertEqual(metrics.billableSeconds, 7200);
        XCTAssertEqual(metrics.nonBillableSeconds, 3600);
        XCTAssertEqual(metrics.billableRatio, 2.0 / 3.0, accuracy: 0.0001);
    }
    
    @MainActor
    func testEarningsUseProjectRateAndCustomOverride() {
        let model = ReportsViewModel();
        let project = Project(name: "Site", colorHex: "#FF0000", hourlyRate: 100);
        let entries = [
            entry("inherits", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 10), projectId: project.id, billable: true),
            entry("overrides", start: date(2026, 6, 1, 10), end: date(2026, 6, 1, 11), projectId: project.id, billable: true, rate: 200)
        ];
        
        let metrics = model.metrics(for: entries, projects: [project]);
        
        XCTAssertEqual(metrics.totalEarnings, 300, accuracy: 0.001);
        XCTAssertEqual(metrics.unbilledEarnings, 300, accuracy: 0.001);
    }
    
    @MainActor
    func testInvoicedEntriesAreExcludedFromUnbilledEarnings() {
        let model = ReportsViewModel();
        let project = Project(name: "Site", colorHex: "#FF0000", hourlyRate: 100);
        let entries = [
            entry("invoiced", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 10), projectId: project.id, billable: true, invoiced: true),
            entry("open", start: date(2026, 6, 1, 10), end: date(2026, 6, 1, 11), projectId: project.id, billable: true, invoiced: false)
        ];
        
        let metrics = model.metrics(for: entries, projects: [project]);
        
        XCTAssertEqual(metrics.totalEarnings, 200, accuracy: 0.001);
        XCTAssertEqual(metrics.unbilledEarnings, 100, accuracy: 0.001);
    }
    
    // MARK: - Filters
    
    @MainActor
    func testClientFilterKeepsOnlyThatClientsProjects() {
        let model = ReportsViewModel();
        let client = Client(name: "Acme");
        let otherClient = Client(name: "Other");
        let project = Project(name: "Acme site", colorHex: "#FF0000", hourlyRate: 100, clientId: client.id);
        let otherProject = Project(name: "Other site", colorHex: "#00FF00", hourlyRate: 100, clientId: otherClient.id);
        
        let entries = [
            entry("mine", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 10), projectId: project.id),
            entry("theirs", start: date(2026, 6, 1, 10), end: date(2026, 6, 1, 11), projectId: otherProject.id)
        ];
        
        model.rangePreset = .custom;
        model.customStart = date(2026, 6, 1);
        model.customEnd = date(2026, 6, 1);
        model.clientId = client.id;
        
        let filtered = model.filter(entries: entries, projects: [project, otherProject]);
        
        XCTAssertEqual(filtered.count, 1);
        XCTAssertEqual(filtered.first?.taskDescription, "mine");
    }
    
    @MainActor
    func testBillableAndUninvoicedToggles() {
        let model = ReportsViewModel();
        let entries = [
            entry("billable open", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 10), billable: true),
            entry("billable invoiced", start: date(2026, 6, 1, 10), end: date(2026, 6, 1, 11), billable: true, invoiced: true),
            entry("non billable", start: date(2026, 6, 1, 11), end: date(2026, 6, 1, 12), billable: false)
        ];
        
        model.rangePreset = .custom;
        model.customStart = date(2026, 6, 1);
        model.customEnd = date(2026, 6, 1);
        
        model.billableOnly = true;
        XCTAssertEqual(model.filter(entries: entries, projects: []).count, 2);
        
        model.billableOnly = false;
        model.uninvoicedOnly = true;
        XCTAssertEqual(model.filter(entries: entries, projects: []).count, 2);
        
        model.billableOnly = true;
        XCTAssertEqual(model.filter(entries: entries, projects: []).count, 1);
    }
    
    @MainActor
    func testDateRangeExcludesEntriesOutsideTheWindow() {
        let model = ReportsViewModel();
        let entries = [
            entry("inside", start: date(2026, 6, 10, 9), end: date(2026, 6, 10, 10)),
            entry("before", start: date(2026, 6, 1, 9), end: date(2026, 6, 1, 10)),
            entry("after", start: date(2026, 6, 20, 9), end: date(2026, 6, 20, 10))
        ];
        
        model.rangePreset = .custom;
        model.customStart = date(2026, 6, 10);
        model.customEnd = date(2026, 6, 10);
        
        let filtered = model.filter(entries: entries, projects: []);
        
        XCTAssertEqual(filtered.count, 1);
        XCTAssertEqual(filtered.first?.taskDescription, "inside");
    }
    
    // MARK: - Range presets
    
    @MainActor
    func testLastMonthCoversThePreviousCalendarMonth() {
        let model = ReportsViewModel();
        model.rangePreset = .lastMonth;
        
        let calendar = Calendar.current;
        let interval = model.dateInterval;
        let previousMonth = calendar.dateInterval(of: .month, for: calendar.date(byAdding: .month, value: -1, to: Date())!)!;
        let currentMonth = calendar.dateInterval(of: .month, for: Date())!;
        
        XCTAssertEqual(interval.start, previousMonth.start);
        XCTAssertEqual(interval.end, previousMonth.end);
        XCTAssertNotEqual(interval.start, currentMonth.start);
        
        // A full month of days, so the chart shows every day of that month.
        let days = calendar.dateComponents([.day], from: interval.start, to: interval.end).day!;
        XCTAssertEqual(days, calendar.range(of: .day, in: .month, for: calendar.date(byAdding: .month, value: -1, to: Date())!)!.count);
    }
    
    @MainActor
    func testTodayPresetCoversOnlyTheCurrentDay() {
        let model = ReportsViewModel();
        model.rangePreset = .today;
        
        let calendar = Calendar.current;
        let start = calendar.startOfDay(for: Date());
        
        XCTAssertEqual(model.dateInterval.start, start);
        XCTAssertEqual(model.dateInterval.duration, 86400, accuracy: 1);
    }
    
    @MainActor
    func testDateRangePresetsCoverTheExpectedWindows() {
        let calendar = Calendar.current;
        let now = Date();
        
        let today = DateRangePreset.today.interval(customStart: now, customEnd: now);
        XCTAssertEqual(today.start, calendar.startOfDay(for: now));
        XCTAssertEqual(today.duration, 86400, accuracy: 1);
        
        let lastMonth = DateRangePreset.lastMonth.interval(customStart: now, customEnd: now);
        let previousMonth = calendar.dateInterval(of: .month, for: calendar.date(byAdding: .month, value: -1, to: now)!)!;
        XCTAssertEqual(lastMonth.start, previousMonth.start);
        XCTAssertEqual(lastMonth.end, previousMonth.end);
        XCTAssertNotEqual(lastMonth.start, calendar.dateInterval(of: .month, for: now)!.start);
        
        let custom = DateRangePreset.custom.interval(
            customStart: date(2026, 6, 10),
            customEnd: date(2026, 6, 12)
        );
        XCTAssertEqual(custom.start, date(2026, 6, 10));
        XCTAssertEqual(custom.end, date(2026, 6, 13), "The end date is inclusive");
    }
    
    @MainActor
    func testDateRangeModelExposesItsInterval() {
        let model = DateRangeModel();
        model.preset = .today;
        XCTAssertEqual(model.dateInterval.duration, 86400, accuracy: 1);
    }
    
    // MARK: - Charts
    
    @MainActor
    func testDailyActivityIncludesEmptyDaysAndSplitsAcrossMidnight() {
        let model = ReportsViewModel();
        let entries = [
            entry("overnight", start: date(2026, 6, 10, 23), end: date(2026, 6, 11, 1))
        ];
        
        model.rangePreset = .custom;
        model.customStart = date(2026, 6, 10);
        model.customEnd = date(2026, 6, 11);
        
        let points = model.dailyActivity(for: entries);
        
        // Two days in the range, each with one hour of the entry.
        XCTAssertEqual(points.count, 2);
        XCTAssertEqual(points[0].seconds, 3600);
        XCTAssertEqual(points[1].seconds, 3600);
    }
    
    @MainActor
    func testProjectDistributionSplitsByProject() {
        let model = ReportsViewModel();
        let project = Project(name: "Site", colorHex: "#FF0000", hourlyRate: 100);
        let entries = [
            entry("a", start: date(2026, 6, 10, 9), end: date(2026, 6, 10, 10), projectId: project.id),
            entry("b", start: date(2026, 6, 10, 10), end: date(2026, 6, 10, 12), projectId: project.id),
            entry("c", start: date(2026, 6, 10, 12), end: date(2026, 6, 10, 13))
        ];
        
        let slices = model.projectDistribution(for: entries, projects: [project]);
        
        XCTAssertEqual(slices.count, 2);
        XCTAssertEqual(slices[0].name, "Site");
        XCTAssertEqual(slices[0].seconds, 10800);
        XCTAssertEqual(slices[1].name, "No project");
        XCTAssertEqual(slices[1].seconds, 3600);
    }
}
