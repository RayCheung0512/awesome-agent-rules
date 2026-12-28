# SwiftUI Stack Add-On

- Check the project manifest, Swift version, deployment targets, and existing architecture before choosing an API.
- Verify views, modifiers, symbols, and availability annotations against the minimum supported OS versions.
- Preserve state ownership: use `@State` for view-owned value, `@Binding` for child mutation, and the existing observable model pattern for shared state.
- Match existing navigation, localization, accessibility, and design-token conventions.
- Keep heavy work out of `body`; isolate it in tasks or models and update UI state on the main actor.
- Respect sendability and actor isolation; never add `@unchecked Sendable` or force unwraps to silence diagnostics.
- Use stable `ForEach` identifiers; never use `id: \.self` for mutable or non-unique data.
- Reproduce the UI or state failure, build the minimum supported target, and test changed models and state transitions.
- Exercise loading, empty, error, Dynamic Type, and dark-mode states when touched; report OS, simulator, and checks run.
