import SwiftUI;

/// A layout that wraps its subviews onto as many lines as needed.
///
/// Used for the tag chips so a long list of tags flows instead of overflowing.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6;
    var lineSpacing: CGFloat = 4;
    
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude;
        var x: CGFloat = 0;
        var y: CGFloat = 0;
        var lineHeight: CGFloat = 0;
        var widest: CGFloat = 0;
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified);
            if x > 0, x + size.width > maxWidth {
                x = 0;
                y += lineHeight + lineSpacing;
                lineHeight = 0;
            }
            x += size.width + spacing;
            lineHeight = max(lineHeight, size.height);
            widest = max(widest, x);
        }
        
        return CGSize(width: min(widest, maxWidth), height: y + lineHeight);
    }
    
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX;
        var y = bounds.minY;
        var lineHeight: CGFloat = 0;
        
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified);
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX;
                y += lineHeight + lineSpacing;
                lineHeight = 0;
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size));
            x += size.width + spacing;
            lineHeight = max(lineHeight, size.height);
        }
    }
}
