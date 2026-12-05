#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import SwiftUIPresentation

private struct Route: Hashable {}

/// How AppKit ended up showing the destination.
enum Presented: Sendable {
    case sheet, popover, nothing
}

@MainActor
private final class Model: ObservableObject {
    @Published var path = PresentationPath()
}

private struct Stack: View {
    @ObservedObject var model: Model
    let host: PresentationHost?

    var body: some View {
        PresentationStack(path: $model.path) {
            Text("Root")
                .frame(width: 200, height: 100)
                .presentationDestination(for: Route.self) { _ in
                    if let host {
                        destination.presentationHost(host)
                    } else {
                        destination
                    }
                }
        }
    }

    private var destination: some View {
        Text("Destination").frame(width: 80, height: 40)
    }
}

@MainActor
private final class Window {
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
        styleMask: [.titled],
        backing: .buffered,
        defer: false
    )

    init(_ view: some View) {
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: view)
        window.orderBack(nil)
    }

    var presented: Presented {
        if window.attachedSheet != nil { return .sheet }
        return window.childWindows?.contains(where: \.isVisible) == true ? .popover : .nothing
    }

    func waits(for presented: Presented) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(10)
        while self.presented != presented, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return self.presented == presented
    }

    func close() {
        if let sheet = window.attachedSheet {
            window.endSheet(sheet)
        }
        window.close()
    }
}

@Suite("Modal host selection on macOS", .serialized)
@MainActor
struct PresentationHostTests {
    @Test("The destination's host decides how it is presented, and dismissing removes it", arguments: [
        (host: PresentationHost?.none, presented: Presented.sheet),
        (host: PresentationHost.sheet, presented: Presented.sheet),
        (host: PresentationHost.popover, presented: Presented.popover),
        // macOS has no full-screen cover.
        (host: PresentationHost.fullScreenCover, presented: Presented.sheet),
    ])
    func host(host: PresentationHost?, presented: Presented) async {
        let model = Model()
        let window = Window(Stack(model: model, host: host))
        defer { window.close() }
        #expect(window.presented == .nothing)

        model.path.present(Route())
        #expect(await window.waits(for: presented))

        model.path.dismiss()
        #expect(await window.waits(for: .nothing))
    }
}
#endif
