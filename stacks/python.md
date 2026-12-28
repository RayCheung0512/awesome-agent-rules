# Python Stack Add-On

- Check supported Python versions, dependency manager, lockfile, and typing level before using language or library APIs.
- Verify imports, parameters, return types, and errors against installed packages or version-matched documentation; never guess them.
- Follow existing sync/async boundaries, package layout, exception hierarchy, and public signatures.
- Reuse installed packages and helpers; do not add a dependency the standard library or codebase already covers.
- Validate external input at boundaries; raise project-consistent errors instead of bare exceptions or silent fallbacks.
- Avoid mutable defaults, truthiness checks for optional values, swallowed exceptions, and naive datetime handling.
- Preserve encoding, path handling, timezone awareness, and resource cleanup in touched I/O.
- Reproduce the bug, run targeted tests plus configured type checks and linting, and add the smallest regression test.
- Check async paths for missing awaits, blocking calls, and unclosed resources; report checks and gaps.
