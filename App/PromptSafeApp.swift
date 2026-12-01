import SwiftUI

@main
struct PromptSafeApp: App {
    @StateObject private var anonymizerModel = AnonymizerViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(anonymizerModel)
        }
    }
}
