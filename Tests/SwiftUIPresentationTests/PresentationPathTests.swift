import Testing
@testable import SwiftUIPresentation

private extension PresentationPath {
    func count(in namespace: PresentationStackNamespace) -> Int {
        stack[namespace]?.path.count ?? 0
    }

    func item(in namespace: PresentationStackNamespace) -> String? {
        stack[namespace]?.item?.value as? String
    }

    func childNamespace(of namespace: PresentationStackNamespace) throws -> PresentationStackNamespace {
        .child(try #require(stack[namespace]?.item?.id))
    }
}

@Suite("PresentationPath")
struct PresentationPathTests {
    /// The root and a namespace that no presented item owns.
    static var namespaces: [PresentationStackNamespace] {
        [.root, .child(PresentationStackKey())]
    }

    @Test("Appending pushes onto the namespace's stack", arguments: namespaces)
    func append(namespace: PresentationStackNamespace) {
        var path = PresentationPath()

        path.append("A", namespace: namespace)
        path.append("B", namespace: namespace)

        #expect(path.count(in: namespace) == 2)
        #expect(!path.isEmpty)
    }

    @Test("Presenting sets the namespace's item and replaces an earlier one", arguments: namespaces)
    func present(namespace: PresentationStackNamespace) {
        var path = PresentationPath()
        path.present("First", over: namespace)
        #expect(path.isPresented(in: namespace))

        path.present("Second", over: namespace)

        #expect(path.item(in: namespace) == "Second")
    }

    @Test("Appending keeps the presented item")
    func appendKeepsItem() {
        var path = PresentationPath()
        path.present("Modal")

        path.append("A")

        #expect(path.item(in: .root) == "Modal")
        #expect(path.count(in: .root) == 1)
    }

    @Test("removeLast pops the stack before it dismisses the item", arguments: namespaces)
    func removeLastOrder(namespace: PresentationStackNamespace) {
        var path = PresentationPath()
        path.present("Modal", over: namespace)
        path.append("A", namespace: namespace)
        path.append("B", namespace: namespace)

        path.removeLast(from: namespace)
        #expect(path.count(in: namespace) == 1)
        path.removeLast(from: namespace)
        #expect(path.count(in: namespace) == 0)
        #expect(path.item(in: namespace) == "Modal")
        path.removeLast(from: namespace)

        #expect(path == PresentationPath())
    }

    @Test("removeLast leaves other namespaces alone", arguments: namespaces)
    func removeLastIsolation(namespace: PresentationStackNamespace) {
        let other = PresentationStackNamespace.child(PresentationStackKey())
        var path = PresentationPath()
        path.append("A", namespace: namespace)
        path.append("B", namespace: other)

        path.removeLast(from: namespace)

        #expect(path.stack[namespace] == nil)
        #expect(path.count(in: other) == 1)
    }

    @Test("removeLast without a namespace acts on the root")
    func removeLastDefaultsToRoot() {
        let child = PresentationStackNamespace.child(PresentationStackKey())
        var path = PresentationPath()
        path.append("Root")
        path.append("Child", namespace: child)

        path.removeLast()

        #expect(path.stack[.root] == nil)
        #expect(path.count(in: child) == 1)
    }

    @Test("removeLast in an empty child closes the sheet that presents it")
    func removeLastClosesParentSheet() throws {
        var path = PresentationPath()
        path.present("Sheet")
        let child = try path.childNamespace(of: .root)

        path.removeLast(from: child)

        #expect(path.isEmpty)
    }

    @Test("Dismissing clears the presented item")
    func dismiss() {
        var path = PresentationPath()
        path.present("Modal")

        path.dismiss(in: .root)

        #expect(path == PresentationPath())
    }

    @Test("Replacing a sheet discards its nested state")
    func replacingSheet() throws {
        var path = PresentationPath()
        path.present("First")
        let first = try path.childNamespace(of: .root)
        path.append("Nested", namespace: first)

        path.present("Second")

        #expect(path.stack[first] == nil)
        #expect(path.item(in: .root) == "Second")
    }

    @Test("Equal values get distinct presentation identities")
    func distinctIdentities() throws {
        var path = PresentationPath()
        path.present("Sheet")
        let first = try path.childNamespace(of: .root)

        path.present("Sheet")

        #expect(try path.childNamespace(of: .root) != first)
    }

    @Test("Dismissing a sheet removes every namespace below it")
    func dismissRemovesTree() throws {
        var path = PresentationPath()
        path.present("Root")
        let child = try path.childNamespace(of: .root)
        path.present("Child", over: child)
        let grandchild = try path.childNamespace(of: child)
        path.append("Leaf", namespace: grandchild)

        path.dismiss(in: .root)

        #expect(path.isEmpty)
        #expect(path.stack[child] == nil)
        #expect(path.stack[grandchild] == nil)
    }

    @Test("A child closes its own sheet before the one that presents it")
    func childDismissesOwnSheetFirst() throws {
        var path = PresentationPath()
        path.present("Root")
        let child = try path.childNamespace(of: .root)
        path.present("Nested", over: child)

        path.dismiss(in: child)

        #expect(path.item(in: .root) == "Root")
        #expect(path.stack[child] == nil)
    }

    @Test("The debug description lists each namespace with its stack depth and item")
    func debugDescription() throws {
        var path = PresentationPath()
        path.append("Pushed")
        path.present("Sheet")
        let child = try path.childNamespace(of: .root)
        path.present("Nested", over: child)

        let lines = path.debugDescription.split(separator: "\n")

        #expect(lines.count == 2)
        #expect(lines.contains("Namespace: root, Path count: 1, Item: Sheet"))
        #expect(lines.contains("Namespace: \(child), Path count: 0, Item: Nested"))
    }

    @Test("An empty path has an empty debug description")
    func emptyDebugDescription() {
        #expect(PresentationPath().debugDescription == "")
    }
}
