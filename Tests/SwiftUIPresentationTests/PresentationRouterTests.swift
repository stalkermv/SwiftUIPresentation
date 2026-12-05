import Testing
@testable import SwiftUIPresentation

@Suite("PresentationRouter")
@MainActor
struct PresentationRouterTests {
    private let box = PathBox()

    private var root: PresentationPath.PresentationContainer? {
        box.path.stack[.root]
    }

    @Test("push appends to the router's namespace and pop removes it")
    func pushAndPop() {
        let router = box.router()
        router.push("A")
        router.push("B")
        #expect(root?.path.count == 2)

        router.pop()

        #expect(root?.path.count == 1)
    }

    @Test("present shows a modal and pop closes it when the stack is empty")
    func presentAndPop() {
        let router = box.router()
        router.present("Modal")
        #expect(router.isPresented)

        router.pop()

        #expect(!router.isPresented)
    }

    @Test("dismiss closes the modal and keeps the stack")
    func dismiss() {
        let router = box.router()
        router.push("A")
        router.present("Modal")

        router.dismiss()

        #expect(root?.item == nil)
        #expect(root?.path.count == 1)
    }

    @Test("dismiss from inside a sheet closes that sheet")
    func dismissFromSheet() throws {
        box.router().present("Sheet")
        let key = try #require(root?.item?.id)

        box.router(in: .child(key)).dismiss()

        #expect(box.path.isEmpty)
    }
}
