# Concepts

Understand the key ideas behind SwiftUIPresentation.

## Presentation Path

A ``PresentationPath`` is like SwiftUI's `NavigationPath`, but it also tracks
modal sheets. Each "namespace" has its own stack of pushed items plus an
optional sheet item.

```swift
// Add to the stack
path.append(user)

// Show a sheet (replaces any existing sheet)
path.present(settings, over: .root)

// Go back (pops from stack, or dismisses sheet if stack is empty)
path.removeLast()
```

## Namespaces

Every sheet you show gets its own child namespace. Apply `embedInPresentation()`
to the destination to give the sheet a navigation stack in that namespace, so
that navigation inside the sheet doesn't interfere with the navigation that's
underneath it. Without it, the sheet has no stack of its own and the environment
router still acts on the parent stack.

```
Root namespace: [Home, UserList]
  └─ Sheet shows Settings
       └─ Settings namespace: [General, Privacy]
```

## Destination Registration

Instead of embedding view creation in your navigation triggers, you register
destinations once and navigate by presenting values:

```swift
// Register what to show for each type
.presentationDestination(for: User.self) { user in
    UserProfile(user: user)
        .presentationHost(.fullScreenCover)
}

// Navigate by presenting values
PresentationLink(value: selectedUser) { ... }
PresentationLink(value: selectedUser, method: .stack) { ... }
```

## Environment Router

The ``PresentationRouter`` is available through the environment, letting any
view trigger navigation without prop drilling:

```swift
@Environment(\.presentation) private var router

Button("Settings") {
    router?.present(SettingsData())
}
```

## Testing and Debugging

Since ``PresentationPath`` uses value semantics, you can easily test navigation
logic without rendering views. Use ``PresentationPath/debugDescription`` to
inspect the current state during development.
