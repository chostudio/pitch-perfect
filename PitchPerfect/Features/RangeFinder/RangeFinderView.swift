import SwiftUI

/// Guides the singer to slide down to their lowest note and up to their highest, then saves a
/// `VoiceRange` that Live Pitch and Infinite Mode use.
struct RangeFinderView: View {
    var body: some View {
        // TODO: two-step flow (low, high) with the live readout and a save button.
        ContentUnavailableView("Range Finder", systemImage: "arrow.up.and.down",
                               description: Text("Slide from your lowest to your highest note."))
            .navigationTitle("Range Finder")
    }
}
