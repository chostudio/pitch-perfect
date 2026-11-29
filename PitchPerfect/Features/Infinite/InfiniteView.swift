import SwiftUI

/// Infinite Mode: target note bars scroll toward a "now" line; the singer's trail must sit on them.
struct InfiniteView: View {
    @State private var session = InfiniteSession()

    var body: some View {
        VStack {
            HStack {
                Text("Score \(session.score)")
                Spacer()
                Text(String(repeating: "♥", count: session.lives))
            }
            .font(.title2.bold())
            // TODO: target lane view with the live trail.
            RoundedRectangle(cornerRadius: 20).fill(.quaternary)
        }
        .padding()
        .navigationTitle("Infinite")
        .task { await session.start() }
        .onDisappear { session.stop() }
    }
}
