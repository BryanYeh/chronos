import SwiftUI;

/// A small tag pill, optionally removable and optionally clickable.
struct TagChip: View {
    let text: String;
    var isActive: Bool = false;
    var onRemove: (() -> Void)? = nil;
    var onClick: (() -> Void)? = nil;
    
    var body: some View {
        HStack(spacing: 3) {
            if let onClick = onClick {
                Button(action: onClick) {
                    label;
                }
                .buttonStyle(.plain);
            } else {
                label;
            }
            
            if let onRemove = onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 7, weight: .bold))
                        .foregroundStyle(.secondary);
                }
                .buttonStyle(.plain)
                .help("Remove \(text)");
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(background, in: Capsule())
        .overlay(Capsule().strokeBorder(border, lineWidth: isActive ? 1 : 0));
    }
    
    private var label: some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
            .lineLimit(1);
    }
    
    private var background: Color {
        return isActive ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.12);
    }
    
    private var border: Color {
        return isActive ? Color.accentColor.opacity(0.6) : Color.clear;
    }
}
