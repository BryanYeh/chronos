import SwiftUI;
import SwiftData;

/// Attaches the entry deletion confirmation and the "cannot be deleted" alert to a view.
///
/// Shared by the timer screen and the entries screen so both behave identically.
struct EntryDeletionDialogs: ViewModifier {
    @Bindable var selection: EntrySelectionViewModel;
    
    @Environment(\.modelContext) private var modelContext;
    
    func body(content: Content) -> some View {
        content
            .confirmationDialog(
                title,
                isPresented: Binding(
                    get: { !selection.pendingDeletion.isEmpty; },
                    set: { if !$0 { selection.pendingDeletion = []; } }
                ),
                presenting: selection.pendingDeletion
            ) { pending in
                Button(buttonTitle(for: pending.count), role: .destructive) {
                    selection.delete(pending, in: modelContext);
                }
                Button("Cancel", role: .cancel) { }
            } message: { pending in
                let total = pending.reduce(0) { $0 + $1.duration(asOf: Date()) };
                return Text("\(pending.count) entr\(pending.count == 1 ? "y" : "ies") (\(DurationFormatter.clock(total))) will be permanently deleted.");
            }
            .alert("Entry cannot be deleted", isPresented: Binding(
                get: { selection.blockedDeletionMessage != nil; },
                set: { if !$0 { selection.blockedDeletionMessage = nil; } }
            )) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(selection.blockedDeletionMessage ?? "");
            }
    }
    
    private var title: String {
        return selection.pendingDeletion.count > 1 ? "Delete these entries?" : "Delete this entry?";
    }
    
    private func buttonTitle(for count: Int) -> String {
        return count > 1 ? "Delete \(count) Entries" : "Delete Entry";
    }
}

extension View {
    func entryDeletionDialogs(_ selection: EntrySelectionViewModel) -> some View {
        return modifier(EntryDeletionDialogs(selection: selection));
    }
}
