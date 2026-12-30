import SwiftUI

@main
struct SwipeCleanApp: App {
    @StateObject private var photoManager = PhotoManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(photoManager)
                .preferredColorScheme(.dark)
        }
    }
}
