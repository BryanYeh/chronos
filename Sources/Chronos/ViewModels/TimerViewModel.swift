import Foundation;
import SwiftData;
import Observation;

/// Core timer engine.
///
/// Owns the lifecycle of the running `TimeEntry` and publishes a live elapsed time
/// that is derived from `Date().timeIntervalSince(startTime)` rather than accumulated
/// ticks, so the displayed duration stays correct even if the tick loop is delayed.
@MainActor
@Observable
final class TimerViewModel {
    /// Immutable snapshot handed to observers (menu bar, etc.).
    struct TimerSnapshot {
        let isRunning: Bool;
        let elapsedSeconds: Int;
        let taskDescription: String;
        let canContinue: Bool;
    }
    
    /// The settings used for the most recent start, reused by quick starts.
    struct StartConfiguration {
        let description: String;
        let projectId: UUID?;
        let tagNames: [String];
        let isBillable: Bool;
        let customHourlyRate: Double?;
    }
    
    private(set) var activeEntry: TimeEntry?;
    private(set) var elapsedSeconds: Int = 0;
    private(set) var lastStoppedEntry: TimeEntry?;
    private(set) var lastErrorMessage: String?;
    private(set) var lastConfiguration: StartConfiguration?;
    
    @ObservationIgnored private var modelContext: ModelContext?;
    @ObservationIgnored private var tickTask: Task<Void, Never>?;
    @ObservationIgnored private var observers: [UUID: (TimerSnapshot) -> Void] = [:];
    
    var isRunning: Bool {
        return activeEntry != nil;
    }
    
    var formattedElapsed: String {
        return DurationFormatter.clock(elapsedSeconds);
    }
    
    var snapshot: TimerSnapshot {
        return TimerSnapshot(
            isRunning: isRunning,
            elapsedSeconds: elapsedSeconds,
            taskDescription: activeEntry?.description ?? lastStoppedEntry?.description ?? "",
            canContinue: lastStoppedEntry != nil
        );
    }
    
    init(modelContext: ModelContext? = nil) {
        self.modelContext = modelContext;
    }
    
    func attach(context: ModelContext) {
        self.modelContext = context;
    }
    
    /// Releases the store-backed context. Must be called before the `ModelContainer`
    /// is deallocated, otherwise SQLite keeps the store file open.
    ///
    /// The cached entries have to go too: a `@Model` object keeps its context alive,
    /// and the context keeps the store file open — which would make a relocation fail.
    func detach() {
        stopTicking();
        activeEntry = nil;
        lastStoppedEntry = nil;
        elapsedSeconds = 0;
        modelContext = nil;
    }
    
    /// Registers an observer that receives every state change. The current snapshot is
    /// delivered immediately so subscribers start in sync.
    @discardableResult
    func addObserver(_ handler: @escaping (TimerSnapshot) -> Void) -> UUID {
        let token = UUID();
        observers[token] = handler;
        handler(snapshot);
        return token;
    }
    
    func removeObserver(_ token: UUID) {
        observers.removeValue(forKey: token);
    }
    
    /// Starts a new running entry.
    func start(description: String, projectId: UUID?, tagNames: [String] = [], isBillable: Bool = false, customHourlyRate: Double? = nil) {
        guard !isRunning, let context = modelContext else { return; }
        let trimmed = description.trimmingCharacters(in: .whitespacesAndNewlines);
        let entry = TimeEntry(
            description: trimmed.isEmpty ? "Untitled" : trimmed,
            startTime: Date(),
            projectId: projectId,
            tagNames: tagNames,
            isBillable: isBillable,
            customHourlyRate: customHourlyRate
        );
        context.insert(entry);
        persist();
        activeEntry = entry;
        lastErrorMessage = nil;
        lastConfiguration = StartConfiguration(
            description: trimmed,
            projectId: projectId,
            tagNames: tagNames,
            isBillable: isBillable,
            customHourlyRate: customHourlyRate
        );
        refreshElapsed();
        startTicking();
        broadcast();
    }
    
    /// Stops the running entry and remembers it as the "continue" candidate.
    func stop() {
        guard let entry = activeEntry else { return; }
        entry.endTime = Date();
        persist();
        activeEntry = nil;
        lastStoppedEntry = entry;
        elapsedSeconds = entry.durationInSeconds;
        stopTicking();
        broadcast();
    }
    
    func toggle(description: String, projectId: UUID?, tagNames: [String] = [], isBillable: Bool = false, customHourlyRate: Double? = nil) {
        if isRunning {
            stop();
        } else {
            start(description: description, projectId: projectId, tagNames: tagNames, isBillable: isBillable, customHourlyRate: customHourlyRate);
        }
    }
    
    /// Toggle used by the menu bar and the global shortcut: reuses the most recent
    /// start configuration so a quick start keeps the last task and project.
    func toggleFromMenuBar() {
        if isRunning {
            stop();
        } else {
            startFromLastConfiguration();
        }
    }
    
    func startFromLastConfiguration() {
        guard let configuration = lastConfiguration else {
            start(description: "", projectId: nil, tagNames: [], isBillable: true);
            return;
        }
        start(
            description: configuration.description,
            projectId: configuration.projectId,
            tagNames: configuration.tagNames,
            isBillable: configuration.isBillable,
            customHourlyRate: configuration.customHourlyRate
        );
    }
    
    /// Starts a new running entry that mirrors an existing one.
    ///
    /// The copy starts now and carries over the description, project, tags, billable
    /// flag and rate of the original.
    /// Clears the timer completely — used when the database is wiped.
    func reset() {
        stopTicking();
        activeEntry = nil;
        lastStoppedEntry = nil;
        elapsedSeconds = 0;
        broadcast();
    }
    
    func startCopy(of entry: TimeEntry) {
        guard !isRunning, let context = modelContext else { return; }
        
        let copy = TimeEntry(
            description: entry.taskDescription,
            startTime: Date(),
            endTime: nil,
            projectId: entry.projectId,
            tagNames: entry.tagNames,
            isBillable: entry.isBillable,
            customHourlyRate: entry.customHourlyRate
        );
        context.insert(copy);
        persist();
        activeEntry = copy;
        lastErrorMessage = nil;
        lastConfiguration = StartConfiguration(
            description: entry.taskDescription,
            projectId: entry.projectId,
            tagNames: entry.tagNames,
            isBillable: entry.isBillable,
            customHourlyRate: entry.customHourlyRate
        );
        refreshElapsed();
        startTicking();
        broadcast();
    }
    
    /// One-click "continue": restarts the most recently stopped entry with a fresh
    /// `startTime`, carrying over description, project, tags and rate.
    func continueLastEntry() {
        guard !isRunning, let previous = lastStoppedEntry, let context = modelContext else { return; }
        let entry = TimeEntry(
            description: previous.description,
            startTime: Date(),
            projectId: previous.projectId,
            tagNames: previous.tagNames,
            isBillable: previous.isBillable,
            customHourlyRate: previous.customHourlyRate
        );
        context.insert(entry);
        persist();
        activeEntry = entry;
        lastErrorMessage = nil;
        lastConfiguration = StartConfiguration(
            description: previous.description,
            projectId: previous.projectId,
            tagNames: previous.tagNames,
            isBillable: previous.isBillable,
            customHourlyRate: previous.customHourlyRate
        );
        refreshElapsed();
        startTicking();
        broadcast();
    }
    
    /// Restores timer state after launch: adopts an entry that was still running
    /// when the app last quit and remembers the most recent stopped entry.
    func restoreState() {
        guard let context = modelContext else { return; }
        var descriptor = FetchDescriptor<TimeEntry>(sortBy: [SortDescriptor(\.startTime, order: .reverse)]);
        descriptor.fetchLimit = 25;
        guard let recent = try? context.fetch(descriptor), !recent.isEmpty else { return; }
        
        if let running = recent.first(where: { $0.endTime == nil }) {
            activeEntry = running;
            refreshElapsed();
            startTicking();
        }
        lastStoppedEntry = recent.first(where: { $0.endTime != nil });
        broadcast();
    }
    
    func refreshElapsed() {
        guard let entry = activeEntry else {
            elapsedSeconds = 0;
            broadcast();
            return;
        }
        elapsedSeconds = entry.durationInSeconds;
        broadcast();
    }
    
    private func broadcast() {
        let current = snapshot;
        for handler in observers.values {
            handler(current);
        }
    }
    
    private func persist() {
        guard let context = modelContext else { return; }
        do {
            try context.save();
        } catch {
            lastErrorMessage = error.localizedDescription;
        }
    }
    
    private func startTicking() {
        tickTask?.cancel();
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 500_000_000);
                guard !Task.isCancelled else { break; }
                self?.refreshElapsed();
            }
        };
    }
    
    private func stopTicking() {
        tickTask?.cancel();
        tickTask = nil;
    }
}
