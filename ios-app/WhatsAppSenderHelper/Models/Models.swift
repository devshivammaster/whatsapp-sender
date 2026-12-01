import Foundation
import UIKit

enum SendStatus: String, Codable, CaseIterable, Identifiable {
    case pending
    case sent
    case skipped

    var id: String { rawValue }

    var label: String {
        switch self {
        case .pending: return "Pending"
        case .sent: return "Sent"
        case .skipped: return "Skipped"
        }
    }
}

enum QueueFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case sent
    case skipped

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "All"
        case .pending: return "Pending"
        case .sent: return "Sent"
        case .skipped: return "Skipped"
        }
    }
}

enum WhatsAppLinkMode: String, Codable, CaseIterable, Identifiable {
    case whatsappApp
    case waMe

    var id: String { rawValue }

    var label: String {
        switch self {
        case .whatsappApp: return "WhatsApp App (Direct)"
        case .waMe: return "wa.me (Universal Link)"
        }
    }
}

struct QueueContact: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var phone: String
    var name: String
    var status: SendStatus = .pending
}

struct SavedContact: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var phone: String
    var note: String = ""
    var createdAt: Date = Date()
}

enum MediaKind: String, Codable {
    case image
    case video
    case file
}

struct MediaAttachment: Identifiable, Hashable {
    let id: UUID = UUID()
    let name: String
    let sizeLabel: String
    let kind: MediaKind
    let fileExtension: String
    let image: UIImage?
    let fileURL: URL?

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: MediaAttachment, rhs: MediaAttachment) -> Bool {
        lhs.id == rhs.id
    }
}

struct PersistedState: Codable {
    var queue: [QueueContact] = []
    var savedContacts: [SavedContact] = []
    var message: String = ""
    var fallbackName: String = "there"
    var countryCode: String = "91"
    var linkMode: WhatsAppLinkMode = .whatsappApp
    var autoMarkSent: Bool = true
    var mediaFirst: Bool = true
}

