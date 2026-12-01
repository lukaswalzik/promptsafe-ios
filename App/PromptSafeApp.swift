import SwiftUI

@main
struct PromptSafeApp: App {
    @StateObject private var anonymizerModel = AnonymizerViewModel()

    var body: some Scene {
        WindowGroup {
            TabView {
                MainAnonymizerView()
                    .tabItem {
                        Label("Schwärzen", systemImage: "shield.lefthalf.filled")
                    }
                RehydrateView()
                    .tabItem {
                        Label("Rückübersetzen", systemImage: "arrow.uturn.backward.circle")
                    }
            }
            .environmentObject(anonymizerModel)
        }
    }
}
