# Rust Stack Add-On

- Check `Cargo.toml` and `Cargo.lock` for crate versions, features, MSRV, traits, and async runtime before calling an API.
- Follow existing ownership and module conventions; never clone or add mutation/synchronization wrappers (`Arc<Mutex<_>>`, `Rc<RefCell<_>>`) solely to silence borrow, lifetime, or `Send` errors.
- Keep public types, traits, signatures, lifetimes stable unless requested; never hold non-`Send` guards or borrows across `.await` or in spawned tasks; verify futures satisfy `Send + 'static`.
- Propagate errors with `?` and project types; avoid `unwrap`, `expect`, and blocking calls on async runtime threads.
- Borrow before cloning; avoid unneeded generics, trait objects, macros, and feature gates.
- Use `unsafe` only with a documented safety invariant and focused tests; never add `unsafe impl Send/Sync` to silence diagnostics.
- Confirm imported traits, methods, and macros in enabled versions; never guess paths, generics, or error conversions.
- Reproduce the failure, then run targeted Cargo tests, `cargo check`, configured Clippy; cover changed ownership, error, concurrency, boundary paths; resolve new warnings in touched code.
- Report exact commands, features, and toolchains run, plus anything left unverified.
