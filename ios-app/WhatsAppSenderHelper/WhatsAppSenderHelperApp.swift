import SwiftUI

@main
struct WhatsAppSenderHelperApp: App {
    @State private var store = SenderStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .preferredColorScheme(.dark)
        }
    }
}

