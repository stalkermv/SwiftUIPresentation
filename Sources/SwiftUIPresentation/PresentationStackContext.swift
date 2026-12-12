import SwiftUI

extension EnvironmentValues {
    var presentationStackNamespace: PresentationStackNamespace {
        get { self[PresentationStackNamespaceKey.self] }
        set { self[PresentationStackNamespaceKey.self] = newValue }
    }
}

private struct PresentationStackNamespaceKey: EnvironmentKey {
    static let defaultValue: PresentationStackNamespace = .root
}
