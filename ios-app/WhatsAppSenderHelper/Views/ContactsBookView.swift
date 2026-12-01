import SwiftUI
import UniformTypeIdentifiers

struct ContactsBookView: View {
    @Environment(SenderStore.self) private var store

    @State private var searchText = ""
    @State private var showAddSheet = false
    @State private var showBulkImportSheet = false
    @State private var showApplePicker = false
    @State private var showFileImporter = false
    @State private var editingContact: SavedContact?

    private var filteredSaved: [SavedContact] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.savedContacts }
        return store.savedContacts.filter {
            $0.name.lowercased().contains(q)
            || $0.phone.contains(q)
            || $0.note.lowercased().contains(q)
        }
    }

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            List {
                // Country Code & Quick Actions Section
                Section {
                    HStack {
                        Text("Default Country Code")
                        Spacer()
                        TextField("91", text: $bindableStore.countryCode)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 70)
                            .textFieldStyle(.roundedBorder)
                    }

                    Button {
                        showAddSheet = true
                    } label: {
                        Label("Add & Save New Contact", systemImage: "person.badge.plus")
                    }

                    Button {
                        showApplePicker = true
                    } label: {
                        Label("Import from iPhone Contacts", systemImage: "person.2.fill")
                    }

                    Button {
                        showBulkImportSheet = true
                    } label: {
                        Label("Paste Bulk Numbers", systemImage: "doc.on.clipboard")
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Import CSV / TXT File", systemImage: "doc.text")
                    }
                } header: {
                    Text("Add & Import")
                } footer: {
                    Text("10-digit numbers automatically get +\(store.countryCode.isEmpty ? "91" : store.countryCode).")
                }

                // Saved Contacts Book Section
                Section {
                    if filteredSaved.isEmpty {
                        Text(store.savedContacts.isEmpty
                             ? "No saved contacts yet. Tap \"Add & Save New Contact\" above."
                             : "No saved contacts match \"\(searchText)\".")
                            .foregroundStyle(.secondary)
                            .font(.subheadline)
                    } else {
                        ForEach(filteredSaved) { contact in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(contact.name.isEmpty ? "+\(contact.phone)" : contact.name)
                                        .font(.body.weight(.medium))
                                    if !contact.name.isEmpty {
                                        Text("+\(contact.phone)")
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    if !contact.note.isEmpty {
                                        Text(contact.note)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }

                                Spacer()

                                Button("Queue") {
                                    store.enqueueSavedContacts([contact])
                                }
                                .buttonStyle(.bordered)
                                .tint(.green)
                                .controlSize(.small)

                                Button {
                                    editingContact = contact
                                } label: {
                                    Image(systemName: "pencil")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 2)
                        }
                        .onDelete { offsets in
                            store.deleteSavedContacts(at: offsets, from: filteredSaved)
                        }
                    }
                } header: {
                    HStack {
                        Text("Saved Contacts (\(store.savedContacts.count))")
                        Spacer()
                        if !filteredSaved.isEmpty {
                            Button("Add All to Queue") {
                                store.enqueueSavedContacts(filteredSaved)
                            }
                            .font(.caption.weight(.semibold))
                            .textCase(nil)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Search saved contacts")
            .navigationTitle("Contacts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddContactSheet()
            }
            .sheet(item: $editingContact) { contact in
                EditContactSheet(contact: contact)
            }
            .sheet(isPresented: $showBulkImportSheet) {
                BulkPasteSheet()
            }
            .sheet(isPresented: $showApplePicker) {
                AppleContactPicker { picked in
                    var addedCount = 0
                    for item in picked {
                        if store.saveContact(name: item.name, rawPhone: item.phone, addToQueue: true) != nil {
                            addedCount += 1
                        }
                    }
                    if addedCount > 0 {
                        store.showToast("Imported \(addedCount) iPhone contact(s) & added to queue.")
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.commaSeparatedText, .plainText],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    let secured = url.startAccessingSecurityScopedResource()
                    defer { if secured { url.stopAccessingSecurityScopedResource() } }
                    if let content = try? String(contentsOf: url, encoding: .utf8) {
                        store.parseAndAddToQueue(content, alsoSaveToBook: true)
                    } else {
                        store.showToast("Could not read CSV/TXT file.", isError: true)
                    }
                }
            }
        }
    }
}

struct AddContactSheet: View {
    @Environment(SenderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var note = ""
    @State private var addToQueue = true
    @State private var saveToIPhoneContacts = false
    @State private var isSaving = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Contact Details") {
                    TextField("Name (e.g. Rahul Sharma)", text: $name)
                        .textContentType(.name)
                    TextField("Phone Number (e.g. 9876543210)", text: $phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                    TextField("Note (optional)", text: $note)
                }

                Section("Options") {
                    Toggle("Add to Sending Queue now", isOn: $addToQueue)
                    Toggle("Also save to iPhone Contacts app", isOn: $saveToIPhoneContacts)
                }
            }
            .navigationTitle("New Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task { await handleSave() }
                    }
                    .disabled(phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSaving)
                }
            }
        }
    }

    @MainActor
    private func handleSave() async {
        isSaving = true
        defer { isSaving = false }

        guard let saved = store.saveContact(
            name: name,
            rawPhone: phone,
            note: note,
            addToQueue: addToQueue
        ) else {
            return
        }

        if saveToIPhoneContacts {
            do {
                try await AppleContactsService.shared.saveToAppleContacts(
                    name: saved.name,
                    phone: saved.phone,
                    note: saved.note
                )
                store.showToast("Saved to App & iPhone Contacts!")
            } catch {
                store.showToast(error.localizedDescription, isError: true)
            }
        }
        dismiss()
    }
}

struct EditContactSheet: View {
    @Environment(SenderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State var contact: SavedContact
    @State private var isSavingToApple = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Edit Contact") {
                    TextField("Name", text: $contact.name)
                    TextField("Phone", text: $contact.phone)
                        .keyboardType(.phonePad)
                    TextField("Note", text: $contact.note)
                }

                Section {
                    Button {
                        Task {
                            isSavingToApple = true
                            defer { isSavingToApple = false }
                            do {
                                try await AppleContactsService.shared.saveToAppleContacts(
                                    name: contact.name,
                                    phone: contact.phone,
                                    note: contact.note
                                )
                                store.showToast("Saved to iPhone Contacts!")
                            } catch {
                                store.showToast(error.localizedDescription, isError: true)
                            }
                        }
                    } label: {
                        Label("Save Copy to iPhone Contacts", systemImage: "person.crop.circle.badge.checkmark")
                    }
                    .disabled(isSavingToApple)
                }
            }
            .navigationTitle("Edit Contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.updateSavedContact(contact)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct BulkPasteSheet: View {
    @Environment(SenderStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var text = ""
    @State private var alsoSaveToBook = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextEditor(text: $text)
                        .frame(minHeight: 160)
                        .font(.body.monospaced())
                } header: {
                    Text("Paste Numbers (one per line)")
                } footer: {
                    Text("Supports: 9876543210, Rahul or 919812345678")
                }

                Section {
                    Toggle("Also save to Saved Contacts", isOn: $alsoSaveToBook)
                }
            }
            .navigationTitle("Bulk Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Load") {
                        store.parseAndAddToQueue(text, alsoSaveToBook: alsoSaveToBook)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

