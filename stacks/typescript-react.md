# TypeScript React Stack Add-On

- Check `package.json`, lockfile, compiler settings, React and framework versions, and generated types before using an API.
- Confirm framework exports, hooks, route helpers, and CSS tokens exist for installed versions; never invent names.
- Match existing component, state, routing, styling, and data-fetching conventions.
- Preserve public props, URL/query behavior, server/client boundaries, and accessibility semantics.
- Type external data at boundaries; never use `any`, unsafe casts, or non-null assertions to silence real errors.
- Keep state local until sharing is required; add no store, library, or wrapper for a one-off need.
- Use effects only for external synchronization; derive values during render and clean up every subscription.
- Use stable list keys, handle loading/empty/error states, and avoid speculative memoization.
- Reproduce the interaction bug, run targeted tests plus type-check, lint, and build when available, and report gaps.
