# DraxState - Release review

## Overall

The current implementation has a coherent small API and has passed the manual edge-case checks reported during development, including callback failures, nested transitions, state removal, Heartbeat toggling, and destruction.

This review is based on the source provided for the release draft. Run the included test runner against the exact ModuleScript you intend to publish.

## API consistency

- `ChangeState` and `ForceChangeState` both require an existing destination.
- `ChangeState` respects `CanChange`; `ForceChangeState` bypasses it.
- Both transition methods are protected by the internal transition lock.
- `AddState` replaces a same-named state rather than rejecting duplicates.
- `ChangeFlags.InitialState` changes the configured initial/fallback state, not the active state.
- `Update` is available regardless of `AutoUpdate`.

## Implementation notes

1. `DraxState.__index = DraxState` is currently not used for method lookup because methods are assigned directly to each `self` instance. This is not a correctness problem, but it means every machine allocates its own method closures. A future refactor could move shared methods onto `DraxState` and store per-instance data separately.
2. The constructor runs the initial state's `OnEnter` before returning. A caller cannot synchronously use the variable receiving `DraxState.new()` from that callback.
3. `AddState` can replace the active state's callbacks without lifecycle notifications. This is valid if intentional, but should be documented.
4. Callback errors are intentionally swallowed after warning. `OnLeave` errors abort transitions; `OnEnter` errors do not roll back a completed transition.
5. The public transition/mutation methods do not return success/failure values. Callers must inspect state or use their own validation if they need that information.
6. `MachineSettings` is exported as a type, but there is no public getter exposing an instance's settings. This is harmless, but the type may be unnecessary as a public export unless consumers need it for annotations.