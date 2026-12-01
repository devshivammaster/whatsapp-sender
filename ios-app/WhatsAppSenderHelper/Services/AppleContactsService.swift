import Foundation
import Contacts
import ContactsUI
import SwiftUI

enum AppleContactsError: LocalizedError {
    case permissionDenied
    case saveFailed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Contacts permission denied. Enable it in Settings > Privacy & Security > Contacts."
        case .saveFailed(let msg):
            return "Could not save to iPhone Contacts: \(msg)"
        }
    }
}

final class AppleContactsService {
    static let shared = AppleContactsService()
    private let store = CNContactStore()

    func requestAccess() async -> Bool {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        switch status {
        case .authorized, .limited:
            return true
        case .notDetermined:
            do {
                return try await store.requestAccess(for: .contacts)
            } catch {
                return false
            }
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    func saveToAppleContacts(name: String, phone: String, note: String) async throws {
        let granted = await requestAccess()
        guard granted else {
            throw AppleContactsError.permissionDenied
        }

        let mutable = CNMutableContact()
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: " ")
            .filter { !$0.isEmpty }

        if let first = parts.first {
            mutable.givenName = first
            if parts.count > 1 {
                mutable.familyName = parts.dropFirst().joined(separator: " ")
            }
        } else {
            mutable.givenName = "WhatsApp Contact"
        }

        let formattedPhone = phone.hasPrefix("+") ? phone : "+\(phone)"
        mutable.phoneNumbers = [
            CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: formattedPhone))
        ]

        if !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            mutable.note = note
        }

        let saveRequest = CNSaveRequest()
        saveRequest.add(mutable, toContainerWithIdentifier: nil)
        do {
            try store.execute(saveRequest)
        } catch {
            throw AppleContactsError.saveFailed(error.localizedDescription)
        }
    }
}

struct AppleContactPicker: UIViewControllerRepresentable {
    var onSelect: ([(name: String, phone: String)]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect)
    }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey, CNContactGivenNameKey, CNContactFamilyNameKey]
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onSelect: ([(name: String, phone: String)]) -> Void

        init(onSelect: @escaping ([(name: String, phone: String)]) -> Void) {
            self.onSelect = onSelect
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
            var results: [(name: String, phone: String)] = []
            for c in contacts {
                let fullName = [c.givenName, c.familyName]
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
                if let firstPhone = c.phoneNumbers.first?.value.stringValue {
                    results.append((name: fullName, phone: firstPhone))
                }
            }
            onSelect(results)
        }
    }
}

