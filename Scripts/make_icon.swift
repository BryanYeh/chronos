import SwiftUI;
import AppKit;
import Foundation;

/// The Chronos app icon: a blue-to-indigo squircle with a stopwatch, matching the
/// app's accent colour and the macOS Big Sur icon shape.
///
/// Rendered at 1024×1024 and then scaled into the `.iconset` by `make_icon.sh`.
struct ChronosIcon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 228, style: .continuous)
                .fill(LinearGradient(
                    colors: [
                        Color(red: 0.36, green: 0.58, blue: 1.00),
                        Color(red: 0.29, green: 0.20, blue: 0.66)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ));
            
            // A soft highlight across the top edge gives the icon some depth.
            RoundedRectangle(cornerRadius: 228, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0)],
                        startPoint: .top,
                        endPoint: .center
                    )
                );
            
            Image(systemName: "stopwatch.fill")
                .font(.system(size: 500, weight: .bold))
                .foregroundStyle(.white)
                .shadow(color: Color.black.opacity(0.22), radius: 26, y: 18)
                .offset(y: -18);
        }
        .frame(width: 1024, height: 1024);
    }
}

@MainActor
func renderIcon(to path: String) throws {
    let renderer = ImageRenderer(content: ChronosIcon());
    renderer.scale = 1;
    renderer.proposedSize = ProposedViewSize(width: 1024, height: 1024);
    
    guard let image = renderer.nsImage,
          let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "ChronosIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not render the icon"]);
    }
    
    try png.write(to: URL(fileURLWithPath: path));
}

@MainActor
func run() {
    let application = NSApplication.shared;
    application.setActivationPolicy(.accessory);
    
    let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Chronos-icon.png";
    
    do {
        try renderIcon(to: output);
        print("WROTE \(output)");
    } catch {
        print("ERROR: \(error.localizedDescription)");
        exit(1);
    }
}

MainActor.assumeIsolated {
    run();
}
