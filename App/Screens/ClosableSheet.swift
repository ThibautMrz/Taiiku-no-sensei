import SwiftUI

/// The views of the assessment and of the library are pages: this gives them a sheet,
/// with its button to close it.
struct ClosableSheet<Content: View>: View {
    @ViewBuilder let content: () -> Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fermer") { dismiss() }.accessibilityIdentifier("close-sheet")
                    }
                }
        }
        .modifier(PageSheet())
    }
}

/// On iPad, a sheet as large as a page: the levels of a whole class need the room.
private struct PageSheet: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.presentationSizing(.page)
        } else {
            content
        }
    }
}
