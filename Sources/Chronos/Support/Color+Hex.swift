import SwiftUI;
import SwiftData;

extension Color {
    /// Builds a colour from a `#RRGGBB` (or `RRGGBB`) hex string.
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted);
        let value = UInt64(cleaned, radix: 16) ?? 0;
        let hasAlpha = cleaned.count == 8;
        let r = Double((value >> (hasAlpha ? 24 : 16)) & 0xFF) / 255.0;
        let g = Double((value >> (hasAlpha ? 16 : 8)) & 0xFF) / 255.0;
        let b = Double((value >> (hasAlpha ? 8 : 0)) & 0xFF) / 255.0;
        let a = hasAlpha ? Double(value & 0xFF) / 255.0 : 1.0;
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a);
    }
    
    /// The `#RRGGBB` representation of this colour, used to persist project colours.
    var hexString: String {
        let nsColor = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(self);
        let r = Int((nsColor.redComponent * 255).rounded());
        let g = Int((nsColor.greenComponent * 255).rounded());
        let b = Int((nsColor.blueComponent * 255).rounded());
        return String(format: "#%02X%02X%02X", r, g, b);
    }
}

extension Project {
    var swiftUIColor: Color {
        return Color(hex: colorHex);
    }
}
