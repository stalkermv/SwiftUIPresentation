import SwiftUI

struct PresentationSheetBuildersModifier: ViewModifier {
    @Environment(\.presentationStackNamespace) private var namespace
    @Binding var path: PresentationPath

    func body(content: Content) -> some View {
        content.backgroundPreferenceValue(PresentationDestinationSheetPreferenceKey.self) { value in
            PresentationModalDestinationHost(
                path: $path,
                namespace: namespace,
                value: value
            )
        }
    }
}

private struct PresentationModalDestinationHost: View {
    @Binding var path: PresentationPath
    let namespace: PresentationStackNamespace
    let value: PresentationDestinationSheetPreferenceKey.Value

    var body: some View {
        let root = value.builders(path.stack[namespace]?.item)

        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *) {
            PresentationAdaptiveDestinationHost(
                root: root,
                path: $path,
                namespace: namespace,
                value: value
            )
        } else {
            PresentationModalHostView(
                path: $path,
                namespace: namespace,
                value: value,
                style: .sheet
            )
        }
    }
}

@available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *)
private struct PresentationAdaptiveDestinationHost: View {
    let root: AnyView
    @Binding var path: PresentationPath
    let namespace: PresentationStackNamespace
    let value: PresentationDestinationSheetPreferenceKey.Value

    var body: some View {
        Group(subviews: root.environment(\.isProbingPresentationHost, true)) { subviews in
            let style = subviews.first?.containerValues.swiftUIPresentationHost ?? .sheet
            PresentationModalHostView(
                path: $path,
                namespace: namespace,
                value: value,
                style: style
            )
        }
    }
}

private struct PresentationModalHostView: View {
    @Binding var path: PresentationPath
    let namespace: PresentationStackNamespace
    let value: PresentationDestinationSheetPreferenceKey.Value
    let style: PresentationHost

    private var effectiveStyle: PresentationHost {
        #if os(iOS)
        style
        #elseif os(macOS)
        style == .fullScreenCover ? .sheet : style
        #else
        // tvOS and watchOS have no popover, and a full-screen cover would not
        // differ from a sheet there, so every host is a sheet.
        .sheet
        #endif
    }

    var body: some View {
        #if os(iOS)
        Color.clear
            .fullScreenCover(isPresented: presentationBinding(for: .fullScreenCover)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
            .sheet(isPresented: presentationBinding(for: .sheet)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
            .popover(isPresented: presentationBinding(for: .popover)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
        #elseif os(macOS)
        Color.clear
            .sheet(isPresented: presentationBinding(for: .sheet)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
            .popover(isPresented: presentationBinding(for: .popover)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
        #else
        Color.clear
            .sheet(isPresented: presentationBinding(for: .sheet)) {
                PresentationDestinationContent(path: $path, namespace: namespace, value: value)
            }
        #endif
    }

    private func presentationBinding(for requestedStyle: PresentationHost) -> Binding<Bool> {
        Binding(
            get: { effectiveStyle == requestedStyle && path.stack[namespace]?.item != nil },
            set: { isPresented in
                guard !isPresented, effectiveStyle == requestedStyle else { return }
                var pathCopy = path
                pathCopy.clearPresentedItem(in: namespace)
                path = pathCopy
            }
        )
    }
}

private struct PresentationDestinationContent: View {
    @Binding var path: PresentationPath
    let namespace: PresentationStackNamespace
    let value: PresentationDestinationSheetPreferenceKey.Value

    var body: some View {
        if let item = path.stack[namespace]?.item {
            value.builders(item)
                .id(item.id)
        }
    }
}

extension EnvironmentValues {
    @Entry var isProbingPresentationHost = false
}

@available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *)
extension ContainerValues {
    @Entry var swiftUIPresentationHost: PresentationHost = .sheet
}

extension View {
    /// Selects the modal host for a destination registered with
    /// ``presentationDestination(for:destination:)``.
    ///
    /// On iOS 18 and macOS 15 or later, the selected host is used directly. On
    /// older runtimes, destinations use a standard sheet host.
    public func presentationHost(_ host: PresentationHost) -> some View {
        modifier(PresentationHostModifier(host: host))
    }

}

private struct PresentationHostModifier: ViewModifier {
    let host: PresentationHost

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, macOS 15.0, tvOS 18.0, watchOS 11.0, visionOS 2.0, *) {
            content.containerValue(\.swiftUIPresentationHost, host)
        } else {
            content
        }
    }
}
