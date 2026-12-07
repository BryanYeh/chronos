import SwiftUI;

struct StorageUnavailableView: View {
    @Environment(AppState.self) private var appState;
    
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary);
            
            Text("Chronos could not open its database")
                .font(.headline);
            
            Text(appState.storageErrorMessage ?? "Unknown error")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled);
            
            Text("Expected location:\n\(appState.storeURL.path)")
                .font(.caption.monospaced())
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center);
            
            Button("Retry") {
                appState.loadContainer();
            }
            .buttonStyle(.borderedProminent);
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity);
    }
}
