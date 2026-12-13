import SwiftUI;

/// A token field for tags: typed or picked tags become chips, and previously used
/// tags are offered as you type.
///
/// The field fills the width it is offered, so it can sit in a row next to other
/// controls; the chips themselves stay left aligned.
struct TagInputView: View {
    @Binding var tags: [String];
    /// Every tag in use, used for the suggestions.
    let corpus: [TagSuggestion];
    var placeholder: String = "Add tag";
    
    @State private var query: String = "";
    @State private var isShowingRecent: Bool = false;
    @FocusState private var isFieldFocused: Bool;
    
    private var matching: [TagSuggestion] {
        return TagHelper.matching(query, in: corpus)
            .filter { !tags.contains($0.name) };
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            FlowLayout(spacing: 6, lineSpacing: 4) {
                ForEach(tags, id: \.self) { tag in
                    TagChip(text: tag, onRemove: {
                        remove(tag);
                    });
                }
                
                HStack(spacing: 4) {
                    TextField(placeholder, text: $query)
                        .textFieldStyle(.plain)
                        .frame(width: 90)
                        .focused($isFieldFocused)
                        .onSubmit {
                            commit(query);
                        };
                    
                    Button {
                        isShowingRecent = true;
                    } label: {
                        Image(systemName: "tag")
                            .font(.caption);
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Recently used tags")
                    .popover(isPresented: $isShowingRecent, arrowEdge: .bottom) {
                        recentTags;
                    }
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6));
            
            if isFieldFocused, !matching.isEmpty {
                suggestions;
            }
        }
    }
    
    // MARK: - Suggestions
    
    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(matching) { suggestion in
                Button {
                    add(suggestion.name);
                } label: {
                    HStack {
                        Text(suggestion.name);
                        Spacer();
                        Text("\(suggestion.count)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary);
                    }
                    .contentShape(Rectangle())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4);
                }
                .buttonStyle(.plain);
                
                if suggestion.id != matching.last?.id {
                    Divider();
                }
            }
        }
        .padding(.vertical, 4)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.2)))
        .shadow(color: .black.opacity(0.15), radius: 6, y: 2);
    }
    
    private var recentTags: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Recent tags")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.top, 8)
                .padding(.bottom, 4);
            
            if corpus.isEmpty {
                Text("No tags used yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8);
            } else {
                ForEach(corpus) { suggestion in
                    Button {
                        add(suggestion.name);
                        isShowingRecent = false;
                    } label: {
                        HStack {
                            Text(suggestion.name);
                            Spacer();
                            Text("\(suggestion.count)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary);
                        }
                        .contentShape(Rectangle())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4);
                    }
                    .buttonStyle(.plain);
                }
                .padding(.bottom, 6);
            }
        }
        .frame(width: 220);
    }
    
    // MARK: - Actions
    
    private func commit(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines);
        guard !trimmed.isEmpty else {
            query = "";
            return;
        }
        
        // A comma separated value adds several tags at once.
        for part in trimmed.split(separator: ",") {
            let name = part.trimmingCharacters(in: .whitespacesAndNewlines);
            if !name.isEmpty, !tags.contains(name) {
                tags.append(name);
            }
        }
        query = "";
    }
    
    private func add(_ name: String) {
        if !tags.contains(name) {
            tags.append(name);
        }
        query = "";
    }
    
    private func remove(_ tag: String) {
        tags.removeAll { $0 == tag };
    }
}
