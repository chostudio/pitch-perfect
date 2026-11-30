import SwiftUI

/// Home screen: a grid of feature cards. Live Pitch is first and largest because it is the core.
struct HomeView: View {
    @Environment(AppState.self) private var appState
    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 16)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    NavigationLink { LivePitchView() } label: {
                        FeatureCard(title: "Live Pitch", subtitle: "Hum or sing and see your note instantly",
                                    systemImage: "waveform", tint: .indigo)
                    }
                    .accessibilityIdentifier("livePitch")
                    LazyVGrid(columns: columns, spacing: 16) {
                        NavigationLink { InfiniteView() } label: {
                            FeatureCard(title: "Infinite", subtitle: "Endless notes to match",
                                        systemImage: "infinity", tint: .orange)
                        }
                        .accessibilityIdentifier("infinite")
                        NavigationLink { RangeFinderView() } label: {
                            FeatureCard(title: "Range Finder", subtitle: "Find your lowest and highest notes",
                                        systemImage: "arrow.up.and.down", tint: .teal)
                        }
                        .accessibilityIdentifier("rangeFinder")
                    }
                }
                .padding()
            }
            .navigationTitle("PitchPerfect")
            .toolbar {
                Menu {
                    Picker("Note names", selection: Binding(get: { appState.showSolfege },
                                                            set: { appState.showSolfege = $0 })) {
                        Text("Letters (C, D, E)").tag(false)
                        Text("Solfège (Do, Re, Mi)").tag(true)
                    }
                } label: {
                    Label("Settings", systemImage: "textformat")
                }
            }
        }
    }
}
