# Verify Every API Before Calling It

## Before Editing
- Before any import or call, locate the symbol in installed source, local types, a generated client, or vendored docs; cite the manifest version and file:line.
- Confirm the exact signature from that version: export path, parameter order and types, return shape, nullability, errors, and sync or async behavior.
- Verify config keys, CLI flags, environment variables, routes, and framework or CSS tokens the same way; read existing call sites for actual usage.
## Hard Bans (Never Do These)
- No invented symbols: never guess imports, aliases, methods, options, flags, defaults, overloads, environment variables, routes, CSS tokens, or return fields.
- No memory-based calls: never infer behavior from another version, naming patterns, or what would make the code compile.
- No compatibility hacks: never add `as any`, `@ts-ignore`, casts, shims, or a new dependency to hide a missing or unverified API.
- No drive-by migration: do not refactor working call sites or upgrade packages unless the task explicitly requires it.
## Verify
- Check every new call against the actual imported types, then run the narrowest typecheck, compile, lint, or test that exercises it.
- If evidence is missing or the check fails, name the gap and use a verified supported alternative or ask one focused question; do not suppress the error.
## Forced Final Output
1. Evidence (manifest version + source location for each new API)
2. Changes (files + verified signatures)
3. Checks run + pass/fail, or the exact behavior left unverified
