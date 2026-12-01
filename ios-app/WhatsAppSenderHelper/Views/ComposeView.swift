import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct ComposeView: View {
    @Environment(SenderStore.self) private var store

    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showFileImporter = false
    @State private var shareFileURL: URL?
    @State private var showShareSheet = false

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            Form {
                // Message Template
                Section {
                    TextEditor(text: $bindableStore.message)
                        .frame(minHeight: 110)

                    HStack {
                        Text("Fallback Name")
                        Spacer()
                        TextField("there", text: $bindableStore.fallbackName)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 140)
                            .textFieldStyle(.roundedBorder)
                    }
                } header: {
                    Text("Message (use {name} for personalization)")
                } footer: {
                    if let previewContact = store.nextPendingContact {
                        Text("Preview: \(store.buildPersonalizedMessage(for: previewContact))")
                    } else if !store.message.isEmpty {
                        let sample = QueueContact(phone: "919876543210", name: store.fallbackName)
                        Text("Preview: \(store.buildPersonalizedMessage(for: sample))")
                    }
                }

                // Media & Attachments
                Section {
                    PhotosPicker(
                        selection: $selectedPhotoItems,
                        matching: .any(of: [.images, .videos]),
                        photoLibrary: .shared()
                    ) {
                        Label("Pick Photos or Videos", systemImage: "photo.on.rectangle.angled")
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Pick PDFs, Docs, or Any File", systemImage: "folder.badge.plus")
                    }

                    ForEach(store.mediaItems) { item in
                        HStack(spacing: 12) {
                            if let img = item.image {
                                Image(uiImage: img)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 44, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            } else {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8)
                                        .fill(Color.blue.opacity(0.15))
                                        .frame(width: 44, height: 44)
                                    Text(item.fileExtension)
                                        .font(.caption2.bold())
                                        .foregroundStyle(.blue)
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Text("\(item.kind == .image ? "Image (copies to clipboard)" : "File (use Share)") • \(item.sizeLabel)")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if item.kind == .image {
                                Button("Copy") {
                                    store.copyImage(item)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            } else if let url = item.fileURL {
                                Button("Share") {
                                    shareFileURL = url
                                    showShareSheet = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            Button(role: .destructive) {
                                store.removeMedia(item.id)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !store.mediaItems.isEmpty {
                        Button("Clear All Media", role: .destructive) {
                            store.clearMedia()
                        }
                    }
                } header: {
                    Text("Files & Media")
                } footer: {
                    Text("Images copy to the iPhone clipboard automatically when you open a chat—just tap Paste in WhatsApp. Use Share for PDFs or videos.")
                }

                // Sending Options
                Section("Sending Options") {
                    Picker("Open With", selection: $bindableStore.linkMode) {
                        ForEach(WhatsAppLinkMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }

                    Toggle("Send media first, then message", isOn: $bindableStore.mediaFirst)
                    Toggle("Auto-mark Sent on open", isOn: $bindableStore.autoMarkSent)
                }
            }
            .navigationTitle("Compose")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedPhotoItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                Task {
                    for (idx, item) in newItems.enumerated() {
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let uiImage = UIImage(data: data) {
                            store.addImageAttachment(image: uiImage, name: "Photo_\(idx + 1).jpg")
                        } else if let movieURL = try? await item.loadTransferable(type: URL.self) {
                            store.addFileAttachment(from: movieURL)
                        }
                    }
                    selectedPhotoItems = []
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [.item],
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    for url in urls {
                        store.addFileAttachment(from: url)
                    }
                }
            }
            .sheet(isPresented: $showShareSheet) {
                if let shareFileURL {
                    ShareSheet(items: [shareFileURL])
                }
            }
        }
    }
}

