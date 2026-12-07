import Foundation;

enum DurationFormatter {
    /// `HH:MM:SS` clock representation.
    static func clock(_ seconds: Int) -> String {
        let total = max(0, seconds);
        let hours = total / 3600;
        let minutes = (total % 3600) / 60;
        let secs = total % 60;
        return String(format: "%02d:%02d:%02d", hours, minutes, secs);
    }
    
    /// Human friendly representation such as `2h 15m` or `45m`.
    static func compact(_ seconds: Int) -> String {
        let total = max(0, seconds);
        let hours = total / 3600;
        let minutes = (total % 3600) / 60;
        if hours > 0 {
            return minutes > 0 ? String(format: "%dh %dm", hours, minutes) : String(format: "%dh", hours);
        }
        if minutes > 0 {
            return String(format: "%dm", minutes);
        }
        return String(format: "%ds", total);
    }
    
    /// Locale aware currency string.
    static func currency(_ amount: Double) -> String {
        let formatter = NumberFormatter();
        formatter.numberStyle = .currency;
        formatter.locale = .current;
        return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount);
    }
    
    /// Decimal representation of an hour count, e.g. `1.25 h`.
    static func hours(_ seconds: Int) -> String {
        let value = Double(max(0, seconds)) / 3600.0;
        return String(format: "%.2f h", value);
    }
}
