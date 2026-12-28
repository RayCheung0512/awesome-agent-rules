# C++ Stack Add-On

- Check build files, compiler, C++ standard, warning flags, and ownership conventions before using a language or library feature.
- Confirm headers, namespaces, signatures, and feature-test macros against vendored dependencies and the target standard.
- Match existing error handling, containers, smart pointers, and naming; introduce no competing style.
- Preserve lifetimes and iterator validity; never return references or views to temporaries or mutate while iterating.
- Use RAII and existing smart pointers; reserve owning raw pointers and manual allocation for boundaries that already require them.
- Avoid undefined behavior: initialize objects, check bounds and arithmetic, and make narrowing conversions explicit and safe.
- Prefer algorithms and standard facilities only after verifying target support; do not assume the newest library feature exists.
- Keep exception and status-code contracts intact, and make move, copy, and `noexcept` behavior deliberate.
- Reproduce the defect, build affected targets with project flags, run targeted tests and configured sanitizers, and report gaps.
