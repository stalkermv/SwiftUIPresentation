#if os(macOS)
import AppKit
import SwiftUI
import Testing
@testable import SwiftUIPresentation

private struct Route: Hashable {}
private struct ChildRoute: Hashable {}

/// How AppKit ended up showing the destination.
enum Presented: Sendable {
    case sheet, popover, nothing
}

enum Embedding: Sendable {
    case hostBeforeEmbed
    case embedBeforeHost
    case embedOnly
    case emptyEmbedThenPopover
}

enum DoubleHost: Sendable {
    case embedded
    case plain
}

@MainActor
private final class Model: ObservableObject {
    @Published var path = PresentationPath()
}

@MainActor
private final class Probe {
    var router: PresentationRouter?
    var appearCount = 0
    var taskCount = 0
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

private struct EmbeddedDestinationContent: View {
    @Environment(\.presentation) private var presentation
    let probe: Probe?

    var body: some View {
        Text("Destination")
            .frame(width: 80, height: 40)
            .presentationDestination(for: ChildRoute.self) { _ in
                Text("Child")
            }
            .onAppear {
                if let probe {
                    probe.router = presentation
                    probe.appearCount += 1
                }
            }
            .task {
                probe?.taskCount += 1
            }
    }
}

private struct EmbeddedStack: View {
    @ObservedObject var model: Model
    let embedding: Embedding
    let probe: Probe?

    var body: some View {
        PresentationStack(path: $model.path) {
            Text("Root")
                .frame(width: 200, height: 100)
                .presentationDestination(for: Route.self) { _ in
                    switch embedding {
                    case .hostBeforeEmbed:
                        destination.presentationHost(.popover).embedInPresentation()
                    case .embedBeforeHost:
                        destination.embedInPresentation().presentationHost(.popover)
                    case .embedOnly:
                        destination.embedInPresentation()
                    case .emptyEmbedThenPopover:
                        EmptyView().embedInPresentation().presentationHost(.popover)
                    }
                }
        }
    }

    private var destination: some View {
        EmbeddedDestinationContent(probe: probe)
    }
}

private struct DoubleHostStack: View {
    @ObservedObject var model: Model
    let kind: DoubleHost

    var body: some View {
        PresentationStack(path: $model.path) {
            Text("Root")
                .frame(width: 200, height: 100)
                .presentationDestination(for: Route.self) { _ in
                    switch kind {
                    case .embedded:
                        destination.presentationHost(.popover).embedInPresentation().presentationHost(.sheet)
                    case .plain:
                        destination.presentationHost(.popover).presentationHost(.sheet)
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

    func waits(until condition: () -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(10)
        while !condition(), ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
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

    @Test("Embedded destinations keep the expected host, and dismissing removes them", arguments: [
        (embedding: Embedding.hostBeforeEmbed, presented: Presented.popover),
        (embedding: Embedding.embedBeforeHost, presented: Presented.popover),
        (embedding: Embedding.embedOnly, presented: Presented.sheet),
        (embedding: Embedding.emptyEmbedThenPopover, presented: Presented.popover),
    ])
    func embeddedHost(embedding: Embedding, presented: Presented) async {
        let model = Model()
        let window = Window(EmbeddedStack(model: model, embedding: embedding, probe: nil))
        defer { window.close() }
        #expect(window.presented == .nothing)

        model.path.present(Route())
        let actual = await window.waits(for: presented) ? presented : window.presented
        #expect(actual == presented, "Expected \(presented) for \(embedding), got \(actual)")

        model.path.dismiss()
        #expect(await window.waits(for: .nothing))
    }

    @Test("When presentationHost is set twice, the inner host wins", arguments: [
        DoubleHost.embedded,
        DoubleHost.plain,
    ])
    func innerHostWins(kind: DoubleHost) async {
        let model = Model()
        let window = Window(DoubleHostStack(model: model, kind: kind))
        defer { window.close() }
        #expect(window.presented == .nothing)

        model.path.present(Route())
        let actual = await window.waits(for: .popover) ? Presented.popover : window.presented
        #expect(actual == .popover, "Expected .popover for \(kind), got \(actual)")

        model.path.dismiss()
        #expect(await window.waits(for: .nothing))
    }

    @Test("The embedded router pushes into the child namespace when the host is set before embedding")
    func embeddedRouterUsesChildNamespace() async throws {
        let model = Model()
        let probe = Probe()
        let window = Window(EmbeddedStack(model: model, embedding: .hostBeforeEmbed, probe: probe))
        defer { window.close() }

        model.path.present(Route())
        let item = try #require(model.path.stack[.root]?.item)
        #expect(await window.waits { probe.router != nil })

        probe.router?.push(ChildRoute())
        #expect(model.path.stack[.root]?.path.isEmpty == true)
        #expect(model.path.stack[.child(item.id)]?.path.count == 1)

        model.path.dismiss()
        #expect(await window.waits(for: .nothing))
    }

    @Test("Embedded content runs onAppear and task once per presentation", arguments: [
        Embedding.hostBeforeEmbed,
        Embedding.embedBeforeHost,
    ])
    func embeddedLifecycleRunsOnce(embedding: Embedding) async {
        let model = Model()
        let probe = Probe()
        let window = Window(EmbeddedStack(model: model, embedding: embedding, probe: probe))
        defer { window.close() }

        model.path.present(Route())
        #expect(await window.waits { window.presented != .nothing && probe.appearCount >= 1 && probe.taskCount >= 1 })
        try? await Task.sleep(for: .milliseconds(200))

        #expect(probe.appearCount == 1)
        #expect(probe.taskCount == 1)

        model.path.dismiss()
        #expect(await window.waits(for: .nothing))
    }
}
#endif
