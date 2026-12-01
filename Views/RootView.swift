import SwiftUI

@MainActor
struct RootView: View {
    @State private var step = 0

    var body: some View {
        VStack(spacing: 12) {
            header
            Picker("Arbeitsschritt", selection: $step) {
                Text("1. Schwärzen").tag(0)
                Text("2. Rückübersetzen").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            if step == 0 {
                MainAnonymizerView()
            } else {
                RehydrateView()
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [.indigo, .blue],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 44, height: 44)
                Image(systemName: "shield.checkerboard")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("PromptSafe")
                    .font(.title3.weight(.bold))
                Text("100 % Lokal & Offline")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.green.opacity(0.9), in: Capsule())
            }
            Spacer()
        }
        .padding(.horizontal)
        .padding(.top, 12)
    }
}
