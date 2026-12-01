import SwiftUI

struct ContentView: View {
    @Environment(SenderStore.self) private var store

    var body: some View {
        ZStack(alignment: .top) {
            TabView {
                QueueView()
                    .tabItem {
                        Label("Queue", systemImage: "paperplane.fill")
                    }
                    .badge(store.pendingCount > 0 ? store.pendingCount : 0)

                ContactsBookView()
                    .tabItem {
                        Label("Contacts", systemImage: "person.crop.circle.badge.plus")
                    }
                    .badge(store.savedContacts.count > 0 ? store.savedContacts.count : 0)

                ComposeView()
                    .tabItem {
                        Label("Compose", systemImage: "square.and.pencil")
                    }
            }
            .tint(Color.green)

            if let toast = store.toastMessage {
                ToastBanner(message: toast, isError: store.toastIsError)
                    .padding(.top, 8)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(100)
            }
        }
        .animation(.spring(duration: 0.25), value: store.toastMessage)
    }
}

struct ToastBanner: View {
    let message: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? .red : .green)
            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isError ? Color.red.opacity(0.5) : Color.green.opacity(0.5), lineWidth: 1)
        )
        .shadow(radius: 8)
    }
}

