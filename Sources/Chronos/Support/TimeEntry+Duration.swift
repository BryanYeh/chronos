import Foundation;
import SwiftData;

extension TimeEntry {
    /// How long the entry ran, measured up to `now` while it is still running.
    func duration(asOf now: Date) -> Int {
        let end = endTime ?? now;
        return Int(end.timeIntervalSince(startTime));
    }
}
