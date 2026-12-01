import SwiftUI

struct QueueView: View {
    @Environment(SenderStore.self) private var store
    @State private var showResetConfirm = false
    @State private var shareFileURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            VStack(spacing: 0) {
                // Progress & Stats Card
                VStack(spacing: 12) {
                    ProgressView(value: store.progress)
                        .tint(.green)

                    HStack(spacing: 16) {
                        StatBadge(title: "Total", value: store.totalCount, color: .primary)
                        StatBadge(title: "Pending", value: store.pendingCount, color: .secondary)
                        StatBadge(title: "Sent", value: store.sentCount, color: .green)
                        StatBadge(title: "Skipped", value: store.skippedCount, color: .orange)
                    }

                    // Filter Pills
                    Picker("Filter", selection: $bindableStore.filter) {
                        ForEach(QueueFilter.allCases) { f in
                            Text(f.label).tag(f)
                        }
                    }
                    .pickerStyle(.segmented)

                    // Primary Action Button
                    Button {
                        if let next = store.nextPendingContact {
                            store.openContactChat(next)
                        }
                    } label: {
                        HStack {
                            Image(systemName: store.imageAttachments.isEmpty ? "paperplane.fill" : "doc.on.clipboard.fill")
                            Text(primaryButtonTitle)
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(store.nextPendingContact == nil)

                    // Media Tray
                    if !store.mediaItems.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(Array(store.imageAttachments.enumerated()), id: \.element.id) { idx, item in
                                    Button {
                                        store.copyImage(item)
                                    } label: {
                                        Label("Copy Img #\(idx + 1)", systemImage: "photo.on.rectangle")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.blue)
                                }

                                ForEach(store.otherAttachments) { item in
                                    if let fileURL = item.fileURL {
                                        Button {
                                            shareFileURL = fileURL
                                            showShareSheet = true
                                        } label: {
                                            Label("Share \(item.fileExtension)", systemImage: "square.and.arrow.up")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .buttonStyle(.bordered)
                                        .tint(.orange)
                                    }
                                }

                                Button {
                                    store.copyActiveMessage()
                                } label: {
                                    Label("Copy Message", systemImage: "text.bubble")
                                        .font(.caption.weight(.semibold))
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                            }
                        }
                    }
                }
                .padding()
                .background(Color(.secondarySystemGroupedBackground))

                // Queue List
                if store.filteredQueue.isEmpty {
                    ContentUnavailableView(
                        store.queue.isEmpty ? "No Contacts in Queue" : "No Matching Contacts",
                        systemImage: store.queue.isEmpty ? "tray" : "line.3.horizontal.decrease.circle",
                        description: Text(store.queue.isEmpty
                            ? "Go to the Contacts tab to add, save, or import contacts."
                            : "Try switching the status filter above.")
                    )
                } else {
                    List {
                        ForEach(Array(store.filteredQueue.enumerated()), id: \.element.id) { idx, contact in
                            QueueRowView(index: idx + 1, contact: contact)
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Sending Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.queue.isEmpty {
                        Button {
                            if let url = store.exportQueueCSV() {
                                shareFileURL = url
                                showShareSheet = true
                            }
                        } label: {
                            Label("Export CSV", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    if !store.queue.isEmpty || !store.message.isEmpty {
                        Button(role: .destructive) {
                            showResetConfirm = true
                        } label: {
                            Text("Reset")
                                .foregroundStyle(.red)
                        }
                    }
                }
            }
            .alert("Reset Queue & Message?", isPresented: $showResetConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    store.resetAll()
                }
            } message: {
                Text("This clears your current sending queue and message. Your Saved Contacts will be kept.")
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareFileURL {
                    ShareSheet(items: [shareFileURL])
                }
            }
        }
    }

    private var primaryButtonTitle: String {
        guard let next = store.nextPendingContact else {
            return store.queue.isEmpty ? "Open Next Chat" : "All Done!"
        }
        if store.imageAttachments.isEmpty {
            return "Open Next (+\(next.phone))"
        } else {
            return "Copy Image & Open Next (+\(next.phone))"
        }
    }
}

struct StatBadge: View {
    let title: String
    let value: Int
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.headline)
                .foregroundStyle(color)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct QueueRowView: View {
    @Environment(SenderStore.self) private var store
    let index: Int
    let contact: QueueContact

    var body: some View {
        HStack(spacing: 12) {
            Text("\(index)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .leading)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(contact.name.isEmpty ? "+\(contact.phone)" : contact.name)
                        .font(.body.weight(.medium))
                    StatusPill(status: contact.status)
                }
                if !contact.name.isEmpty {
                    Text("+\(contact.phone)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Button("Open") {
                store.openContactChat(contact)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .controlSize(.small)

            Menu {
                if contact.status != .sent {
                    Button {
                        store.setStatus(contact.id, status: .sent)
                    } label: {
                        Label("Mark Sent", systemImage: "checkmark.circle")
                    }
                }
                if contact.status != .skipped {
                    Button {
                        store.setStatus(contact.id, status: .skipped)
                    } label: {
                        Label("Skip", systemImage: "forward.end")
                    }
                }
                if contact.status != .pending {
                    Button {
                        store.setStatus(contact.id, status: .pending)
                    } label: {
                        Label("Reset to Pending", systemImage: "arrow.counterclockwise")
                    }
                }
                Divider()
                Button(role: .destructive) {
                    store.removeFromQueue(contact.id)
                } label: {
                    Label("Remove from Queue", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct StatusPill: View {
    let status: SendStatus

    var body: some View {
        Text(status.label)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(bgColor, in: Capsule())
            .foregroundStyle(fgColor)
    }

    private var bgColor: Color {
        switch status {
        case .pending: return Color.gray.opacity(0.2)
        case .sent: return Color.green.opacity(0.2)
        case .skipped: return Color.orange.opacity(0.2)
        }
    }

    private var fgColor: Color {
        switch status {
        case .pending: return .secondary
        case .sent: return .green
        case .skipped: return .orange
        }
    }
}

