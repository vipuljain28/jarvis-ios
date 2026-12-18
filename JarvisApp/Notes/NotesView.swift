#if os(iOS) && canImport(SwiftUI)
import SwiftUI
import JarvisCore

struct NotesView: View {
    @StateObject private var model: NotesViewModel
    @State private var searchText = ""
    @State private var showingEditor = false
    @State private var selectedNote: LocalNote?
    @State private var pendingDeletion: LocalNote?
    @AppStorage("jarvis.notesAssistantAccessEnabled") private var assistantNotesAccessEnabled = false

    init(repository: any NotesRepository) {
        _model = StateObject(wrappedValue: NotesViewModel(repository: repository))
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if model.notes.isEmpty {
                        ContentUnavailableView(
                            searchText.isEmpty ? "No Notes Yet" : "No Matching Notes",
                            systemImage: "note.text",
                            description: Text(searchText.isEmpty
                                ? "Create a note to keep information privately on this iPhone."
                                : "Try a different search phrase.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(model.notes) { note in
                            Button {
                                selectedNote = note
                                showingEditor = true
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(note.title)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    if !note.body.isEmpty {
                                        Text(note.body)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                    Text("Updated \(note.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Edit note: \(note.title)")
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    pendingDeletion = note
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                Section("Assistant access") {
                    Toggle("Allow Jarvis to use my notes", isOn: $assistantNotesAccessEnabled)
                        .accessibilityHint("When enabled, the on-device assistant can search, read and update notes after the usual action checks.")
                    Text(assistantNotesAccessEnabled
                        ? "Local note tools are available to the on-device assistant. Updates and deletions still require confirmation."
                        : "Off by default. Your notes remain available in this screen but are not exposed to assistant tools.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .overlay(alignment: .top) {
                if model.isLoading {
                    ProgressView()
                        .padding(.top, 8)
                        .accessibilityLabel("Loading notes")
                }
            }
            .navigationTitle("Notes")
            .searchable(text: $searchText, prompt: "Search notes")
            .onChange(of: searchText) { _, newValue in
                Task { await model.load(search: newValue) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        selectedNote = nil
                        showingEditor = true
                    } label: {
                        Label("New note", systemImage: "plus")
                    }
                    .accessibilityIdentifier("notes.create")
                }
            }
            .sheet(isPresented: $showingEditor, onDismiss: { selectedNote = nil }) {
                NoteEditorView(note: selectedNote) { title, body in
                    await model.save(title: title, body: body, id: selectedNote?.id)
                }
            }
            .confirmationDialog(
                "Delete this note?",
                isPresented: Binding(
                    get: { pendingDeletion != nil },
                    set: { if !$0 { pendingDeletion = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete Note", role: .destructive) {
                    guard let note = pendingDeletion else { return }
                    pendingDeletion = nil
                    Task { await model.delete(id: note.id) }
                }
                Button("Cancel", role: .cancel) { pendingDeletion = nil }
            } message: {
                Text("This permanently deletes the selected local note.")
            }
            .alert(
                "Notes",
                isPresented: Binding(
                    get: { model.errorMessage != nil },
                    set: { if !$0 { model.clearError() } }
                )
            ) {
                Button("OK", role: .cancel) { model.clearError() }
            } message: {
                Text(model.errorMessage ?? "")
            }
            .task { await model.load() }
        }
    }
}

private struct NoteEditorView: View {
    let note: LocalNote?
    let onSave: (String, String) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var bodyText: String
    @State private var saveError: String?
    @State private var isSaving = false

    init(note: LocalNote?, onSave: @escaping (String, String) async -> String?) {
        self.note = note
        self.onSave = onSave
        _title = State(initialValue: note?.title ?? "")
        _bodyText = State(initialValue: note?.body ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Note title", text: $title)
                        .textInputAutocapitalization(.sentences)
                        .accessibilityLabel("Note title")
                }
                Section("Note") {
                    TextEditor(text: $bodyText)
                        .frame(minHeight: 260)
                        .accessibilityLabel("Note body")
                }
                if let saveError {
                    Section {
                        Text(saveError)
                            .foregroundStyle(.red)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle(note == nil ? "New Note" : "Edit Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(isSaving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        saveError = await onSave(title, bodyText)
        if saveError == nil { dismiss() }
    }
}
#endif
