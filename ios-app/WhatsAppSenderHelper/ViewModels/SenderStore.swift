import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers

@Observable
final class SenderStore {
    var queue: [QueueContact] = [] { didSet { save() } }
    var savedContacts: [SavedContact] = [] { didSet { save() } }
    var message: String = "" { didSet { save() } }
    var fallbackName: String = "there" { didSet { save() } }
    var countryCode: String = "91" { didSet { save() } }
    var linkMode: WhatsAppLinkMode = .whatsappApp { didSet { save() } }
    var autoMarkSent: Bool = true { didSet { save() } }
    var mediaFirst: Bool = true { didSet { save() } }

    var filter: QueueFilter = .all
    var mediaItems: [MediaAttachment] = []
    var activeContactId: UUID?

    var toastMessage: String?
    var toastIsError: Bool = false

    private let storageKey = "wa_free_sender_ios_v1"
    private var toastTask: Task<Void, Never>?

    init() {
        load()
    }

    // MARK: - Computed Stats

    var totalCount: Int { queue.count }
    var sentCount: Int { queue.filter { $0.status == .sent }.count }
    var skippedCount: Int { queue.filter { $0.status == .skipped }.count }
    var pendingCount: Int { totalCount - sentCount - skippedCount }

    var progress: Double {
        guard totalCount > 0 else { return 0 }
        return Double(sentCount + skippedCount) / Double(totalCount)
    }

    var filteredQueue: [QueueContact] {
        switch filter {
        case .all: return queue
        case .pending: return queue.filter { $0.status == .pending }
        case .sent: return queue.filter { $0.status == .sent }
        case .skipped: return queue.filter { $0.status == .skipped }
        }
    }

    var nextPendingContact: QueueContact? {
        queue.first { $0.status == .pending }
    }

    var imageAttachments: [MediaAttachment] {
        mediaItems.filter { $0.kind == .image }
    }

    var otherAttachments: [MediaAttachment] {
        mediaItems.filter { $0.kind != .image }
    }

    // MARK: - Toast

    func showToast(_ text: String, isError: Bool = false) {
        toastTask?.cancel()
        toastMessage = text
        toastIsError = isError
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    // MARK: - Phone Normalization & Parsing

    func normalizePhone(_ raw: String, defaultCC: String? = nil) -> String? {
        var digits = raw.filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        let cc = (defaultCC ?? countryCode).filter(\.isNumber)
        if digits.count == 10 && !cc.isEmpty {
            digits = cc + digits
        }
        guard digits.count >= 7 && digits.count <= 15 else { return nil }
        return digits
    }

    @discardableResult
    func parseAndAddToQueue(_ text: String, alsoSaveToBook: Bool = false) -> (added: Int, skipped: Int) {
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var seenQueue = Set(queue.map(\.phone))
        var seenBook = Set(savedContacts.map(\.phone))
        var added = 0
        var skipped = 0

        for line in lines {
            let parts = line
                .components(separatedBy: CharacterSet(charactersIn: ",;\t"))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            var phone: String?
            var name = ""

            if parts.count == 1 {
                phone = normalizePhone(parts[0])
            } else if parts.count >= 2 {
                if let p0 = normalizePhone(parts[0]) {
                    phone = p0
                    name = parts[1]
                } else if let p1 = normalizePhone(parts[1]) {
                    phone = p1
                    name = parts[0]
                }
            }

            guard let validPhone = phone else {
                skipped += 1
                continue
            }

            if !seenQueue.contains(validPhone) {
                seenQueue.insert(validPhone)
                queue.append(QueueContact(phone: validPhone, name: name, status: .pending))
                added += 1
            }

            if alsoSaveToBook && !seenBook.contains(validPhone) {
                seenBook.insert(validPhone)
                savedContacts.insert(SavedContact(name: name, phone: validPhone), at: 0)
            }
        }

        let summary = "Added \(added) contact(s)." + (skipped > 0 ? " Skipped \(skipped) invalid." : "")
        showToast(summary, isError: added == 0 && skipped > 0)
        return (added, skipped)
    }

    // MARK: - Saved Contacts Book

    @discardableResult
    func saveContact(name: String, rawPhone: String, note: String = "", addToQueue: Bool = false) -> SavedContact? {
        guard let phone = normalizePhone(rawPhone) else {
            showToast("Enter a valid phone number (7–15 digits).", isError: true)
            return nil
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        let saved: SavedContact
        if let idx = savedContacts.firstIndex(where: { $0.phone == phone }) {
            savedContacts[idx].name = trimmedName.isEmpty ? savedContacts[idx].name : trimmedName
            savedContacts[idx].note = trimmedNote.isEmpty ? savedContacts[idx].note : trimmedNote
            saved = savedContacts[idx]
            showToast("Updated saved contact +\(phone).")
        } else {
            let newContact = SavedContact(name: trimmedName, phone: phone, note: trimmedNote)
            savedContacts.insert(newContact, at: 0)
            saved = newContact
            showToast("Saved \(trimmedName.isEmpty ? "+\(phone)" : trimmedName) to Contacts.")
        }

        if addToQueue {
            enqueueSavedContacts([saved])
        }
        return saved
    }

    func updateSavedContact(_ contact: SavedContact) {
        guard let idx = savedContacts.firstIndex(where: { $0.id == contact.id }) else { return }
        if let normalized = normalizePhone(contact.phone) {
            var updated = contact
            updated.phone = normalized
            savedContacts[idx] = updated
            showToast("Contact updated.")
        } else {
            showToast("Invalid phone number.", isError: true)
        }
    }

    func deleteSavedContacts(at offsets: IndexSet, from list: [SavedContact]) {
        let idsToDelete = Set(offsets.map { list[$0].id })
        savedContacts.removeAll { idsToDelete.contains($0.id) }
    }

    func enqueueSavedContacts(_ contacts: [SavedContact]) {
        var seen = Set(queue.map(\.phone))
        var added = 0
        for c in contacts where !seen.contains(c.phone) {
            seen.insert(c.phone)
            queue.append(QueueContact(phone: c.phone, name: c.name, status: .pending))
            added += 1
        }
        if added > 0 {
            showToast("Added \(added) contact(s) to queue.")
        } else {
            showToast("Already in queue.")
        }
    }

    // MARK: - Queue Actions

    func setStatus(_ contactId: UUID, status: SendStatus) {
        guard let idx = queue.firstIndex(where: { $0.id == contactId }) else { return }
        queue[idx].status = status
    }

    func removeFromQueue(_ contactId: UUID) {
        queue.removeAll { $0.id == contactId }
    }

    func buildPersonalizedMessage(for contact: QueueContact) -> String {
        let trimmed = contact.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let nameToUse = trimmed.isEmpty ? (fallbackName.isEmpty ? "there" : fallbackName) : trimmed
        return message.replacingOccurrences(of: "{name}", with: nameToUse, options: .caseInsensitive)
    }

    func buildWhatsAppURL(for contact: QueueContact) -> URL? {
        let deferText = mediaFirst && !mediaItems.isEmpty
        let text = deferText ? "" : buildPersonalizedMessage(for: contact)
        let encodedText = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""

        let urlString: String
        switch linkMode {
        case .whatsappApp:
            let appBase = "whatsapp://send?phone=\(contact.phone)"
            urlString = deferText || encodedText.isEmpty ? appBase : "\(appBase)&text=\(encodedText)"
        case .waMe:
            let webBase = "https://wa.me/\(contact.phone)"
            urlString = deferText || encodedText.isEmpty ? webBase : "\(webBase)?text=\(encodedText)"
        }

        return URL(string: urlString)
    }

    @MainActor
    func openContactChat(_ contact: QueueContact) {
        activeContactId = contact.id

        if let firstImage = imageAttachments.first?.image {
            UIPasteboard.general.image = firstImage
            if imageAttachments.count > 1 || !otherAttachments.isEmpty {
                showToast("Image #1 copied! Paste in WhatsApp, then use Media Tray for more.")
            } else {
                showToast("Image #1 copied! Paste in WhatsApp & send.")
            }
        } else if !otherAttachments.isEmpty {
            showToast("Opening +\(contact.phone). Use Share File in Media Tray for attachments.")
        } else {
            showToast("Opening WhatsApp for +\(contact.phone)...")
        }

        if let url = buildWhatsAppURL(for: contact) {
            UIApplication.shared.open(url) { [weak self] success in
                guard let self else { return }
                if !success, self.linkMode == .whatsappApp,
                   let fallback = URL(string: "https://wa.me/\(contact.phone)") {
                    UIApplication.shared.open(fallback)
                }
            }
        }

        if autoMarkSent && contact.status == .pending {
            setStatus(contact.id, status: .sent)
        }
    }

    @MainActor
    func copyActiveMessage() {
        let target = queue.first(where: { $0.id == activeContactId })
            ?? nextPendingContact
            ?? queue.first

        let text = target.map { buildPersonalizedMessage(for: $0) } ?? message
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showToast("Message is empty.", isError: true)
            return
        }

        UIPasteboard.general.string = text
        if let target {
            showToast("Message copied for +\(target.phone)!")
        } else {
            showToast("Message copied!")
        }
    }

    @MainActor
    func copyImage(_ attachment: MediaAttachment) {
        guard let image = attachment.image else { return }
        UIPasteboard.general.image = image
        showToast("Copied \"\(attachment.name)\" to clipboard! Paste in WhatsApp.")
    }

    // MARK: - Media Management

    func addImageAttachment(image: UIImage, name: String) {
        let data = image.jpegData(compressionQuality: 0.9)
        let size = formatBytes(data?.count ?? 0)
        let item = MediaAttachment(
            name: name,
            sizeLabel: size,
            kind: .image,
            fileExtension: "IMG",
            image: image,
            fileURL: nil
        )
        mediaItems.append(item)
        if imageAttachments.count == 1 {
            UIPasteboard.general.image = image
        }
        showToast("Added image \(name).")
    }

    func addFileAttachment(from url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer {
            if secured { url.stopAccessingSecurityScopedResource() }
        }

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("WASenderMedia", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let destURL = tempDir.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: destURL)
        try? FileManager.default.copyItem(at: url, to: destURL)

        let attrs = try? FileManager.default.attributesOfItem(atPath: destURL.path)
        let byteCount = (attrs?[.size] as? Int) ?? 0
        let ext = url.pathExtension.isEmpty ? "FILE" : url.pathExtension.uppercased()
        let type = UTType(filenameExtension: url.pathExtension)

        if let type, type.conforms(to: .image), let img = UIImage(contentsOfFile: destURL.path) {
            let item = MediaAttachment(
                name: url.lastPathComponent,
                sizeLabel: formatBytes(byteCount),
                kind: .image,
                fileExtension: ext,
                image: img,
                fileURL: destURL
            )
            mediaItems.append(item)
            if imageAttachments.count == 1 {
                UIPasteboard.general.image = img
            }
        } else {
            let kind: MediaKind = (type?.conforms(to: .movie) == true || type?.conforms(to: .video) == true) ? .video : .file
            let item = MediaAttachment(
                name: url.lastPathComponent,
                sizeLabel: formatBytes(byteCount),
                kind: kind,
                fileExtension: String(ext.prefix(5)),
                image: nil,
                fileURL: destURL
            )
            mediaItems.append(item)
        }
        showToast("Added \(url.lastPathComponent).")
    }

    func removeMedia(_ id: UUID) {
        mediaItems.removeAll { $0.id == id }
    }

    func clearMedia() {
        mediaItems.removeAll()
    }

    // MARK: - Export & Reset

    func exportQueueCSV() -> URL? {
        guard !queue.isEmpty else { return nil }
        var rows = ["phone,name,status"]
        for c in queue {
            let safeName = c.name.replacingOccurrences(of: "\"", with: "\"\"")
            rows.append("\(c.phone),\"\(safeName)\",\(c.status.rawValue)")
        }
        let csv = rows.joined(separator: "\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("whatsapp-queue-status.csv")
        try? csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func resetAll() {
        queue = []
        message = ""
        activeContactId = nil
        showToast("Queue & message cleared. Saved contacts kept.")
    }

    private func formatBytes(_ bytes: Int) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.1f KB", Double(bytes) / 1024.0) }
        return String(format: "%.1f MB", Double(bytes) / (1024.0 * 1024.0))
    }

    // MARK: - Persistence

    private func save() {
        let state = PersistedState(
            queue: queue,
            savedContacts: savedContacts,
            message: message,
            fallbackName: fallbackName,
            countryCode: countryCode,
            linkMode: linkMode,
            autoMarkSent: autoMarkSent,
            mediaFirst: mediaFirst
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else {
            return
        }
        self.queue = state.queue
        self.savedContacts = state.savedContacts
        self.message = state.message
        self.fallbackName = state.fallbackName
        self.countryCode = state.countryCode
        self.linkMode = state.linkMode
        self.autoMarkSent = state.autoMarkSent
        self.mediaFirst = state.mediaFirst
    }
}

