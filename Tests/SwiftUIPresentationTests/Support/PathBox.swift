import SwiftUI
@testable import SwiftUIPresentation

/// Holds a presentation path so that routers can be driven through a binding.
@MainActor
final class PathBox {
    var path = PresentationPath()

    func router(in namespace: PresentationStackNamespace = .root) -> PresentationRouter {
        PresentationRouter(
            namespace: namespace,
            presentationPath: Binding(get: { self.path }, set: { self.path = $0 })
        )
    }
}
