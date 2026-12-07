# DraxState

A lightweight state machine module for Roblox Luau.

DraxState lets you define named states, attach lifecycle callbacks, control whether a state can be left, and update the active state manually or through `RunService.Heartbeat`.

## Features

- Named states with `OnEnter`, `OnUpdate`, and `OnLeave` callbacks
- Optional `CanChange` protection
- Forced transitions through `ForceChangeState`
- Configurable initial state and removal fallback
- Automatic or manual updates
- Protected callbacks (`xpcall` with traceback)
- Transition re-entrancy protection
- Explicit cleanup through `Destroy()`

## Installation

1. Put the `DraxState` ModuleScript somewhere accessible, such as `ReplicatedStorage`.
2. Require it from a Script or LocalScript:

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DraxState = require(ReplicatedStorage:WaitForChild("DraxState"))
```

The module uses `RunService.Heartbeat` for automatic updates. Create and use each machine on the side where its callbacks should run.

## Quick start

```lua
local DraxState = require(game.ReplicatedStorage.DraxState)

local Machine = DraxState.new({
    InitialState = "Idle",
    AutoUpdate = true,
    StateFlags = {
        OnEnter = function(PreviousState)
            print("Entered Idle from", PreviousState)
        end,

        OnUpdate = function(DeltaTime)
            -- Runs every Heartbeat while Idle is active.
        end,

        OnLeave = function(NextState)
            print("Leaving Idle for", NextState)
        end,

        CanChange = true,
    },
})

Machine:AddState("Running", {
    OnEnter = function(PreviousState)
        print("Entered Running from", PreviousState)
    end,
})

Machine:ChangeState("Running")

print(Machine:GetCurrentState()) -- Running
print(Machine:GetPreviousState()) -- Idle

Machine:Destroy()
```

## Constructor

### `DraxState.new(StarterFlags?)`

Creates and returns a new state machine.

`StarterFlags` is optional.

| Field | Type | Default | Description |
|---|---|---:|---|
| `InitialState` | `string?` | `nil` | Name of the initial state. A valid non-empty name creates the state if it doesn't exist. |
| `StateFlags` | `StateFlags?` | `nil` | Callback/behavior flags for the initial state, but only when that state needs to be created. |
| `ChangeStateOnRemove` | `boolean?` | `true` | When removing the active state, try to transition to `InitialState`. |
| `AutoUpdate` | `boolean?` | `true` | Connects the machine to `RunService.Heartbeat` so the active state's `OnUpdate` runs automatically. |

Invalid `InitialState` values are warned about and ignored. `StateFlags` are ignored when the named initial state already exists.

The constructor sets the initial state and invokes its `OnEnter` callback before returning the machine. Consequently, the initial `OnEnter` callback cannot use a variable that is only assigned the result of `DraxState.new()`:

```lua
local Machine

Machine = DraxState.new({
    InitialState = "Idle",
    StateFlags = {
        OnEnter = function()
            -- Machine is assigned only after DraxState.new() returns.
        end,
    },
})
```

If an initial callback needs to interact with the returned machine, defer that interaction until after construction, or initialize the machine without an initial state and configure it afterward.

## State flags

These flags can be supplied through the constructor's `StateFlags` or through `AddState`.

| Field | Type | Description |
|---|---|---|
| `OnEnter` | `((PreviousState: string?) -> ())?` | Runs after entering the state. Receives the state that was active before the transition. |
| `OnUpdate` | `((DeltaTime: number?) -> ())?` | Runs while the state is active. Receives `DeltaTime` during automatic updates, or the value passed to `Update()`. |
| `OnLeave` | `((NextState: string?) -> ())?` | Runs before leaving the state. Receives the requested destination state, or `nil` when leaving without a replacement. |
| `CanChange` | `boolean?` | Defaults to `true`. When `false`, blocks ordinary `ChangeState()` calls from leaving this state. |

Invalid callback values are ignored when a state is created. `CanChange` defaults to `true` unless a boolean is supplied.

### Callback order

For a successful transition from `Idle` to `Running`:

1. `Idle.OnLeave("Running")`
2. The machine updates its current and previous state.
3. `Running.OnEnter("Idle")`

`OnUpdate` runs only for the current state.

## Public methods

### `Machine:ChangeFlags(Flags?)`

Updates machine configuration.

- `InitialState`: sets the configured initial state. If it doesn't exist, it is created using `Flags.StateFlags`.
- `StateFlags`: used only if `InitialState` needs to be created.
- `ChangeStateOnRemove`: updates the removal fallback behavior.
- `AutoUpdate`: connects or disconnects the Heartbeat connection.

Changing `InitialState` does **not** immediately change the active state. It changes the configured initial state used by removal behavior.

Calls are rejected while a transition is running or after the machine is destroyed.

### `Machine:AddState(State, StateFlags?)`

Adds a state, or replaces the definition of a state with the same name.

- `State` must be a non-empty string.
- Existing state callbacks and `CanChange` are replaced by the supplied flags/defaults.
- Replacing the active state does not invoke `OnLeave` or `OnEnter`.
- Calls are rejected while a transition is running or after destruction.

### `Machine:RemoveState(State)`

Removes an existing state.

If the state is active:
- With `ChangeStateOnRemove = true`, the machine attempts to transition to the configured initial state, provided it exists and is not the state being removed.
- Otherwise, the machine transitions to `nil`.
- If the required `OnLeave` callback errors, the transition is aborted and the state is not removed.

Removing the configured initial state clears the configured initial-state setting.

### `Machine:ChangeState(NewState)`

Attempts an ordinary transition.

- The destination must already exist.
- Does nothing if the destination is already active.
- Respects the current state's `CanChange`.
- Rejects nested transitions while another transition is running.

### `Machine:ForceChangeState(NewState)`

Attempts a forced transition.

- The destination must already exist.
- Does nothing if the destination is already active.
- Bypasses the current state's `CanChange`.
- Does **not** bypass the transition lock: nested transitions are still rejected.

### `Machine:Update(DeltaTime?)`

Manually invokes the current state's `OnUpdate`, if present.

This works whether `AutoUpdate` is enabled or disabled. It does nothing during a transition or after destruction.

### `Machine:GetCurrentState()`

Returns the current state name, or `nil` if there is no active state. Returns `nil` after destruction.

### `Machine:GetPreviousState()`

Returns the previous state name, or `nil` if no transition has established one. Returns `nil` after destruction.

### `Machine:HasState(State)`

Returns `true` if the named state exists; otherwise returns `false`.

### `Machine:Destroy()`

Disconnects the Heartbeat connection, clears states/settings, and marks the machine as destroyed. Repeated destruction is ignored with a warning.

After destruction, the machine should be treated as unusable.

## Error and transition behavior

- Callbacks are executed through `xpcall` with `debug.traceback`; callback errors are warned rather than propagated to the caller.
- If `OnLeave` errors, the transition is aborted. The old state remains active.
- If `OnEnter` errors, the transition has already happened. The new state remains active; there is no rollback.
- `OnUpdate` errors are warned. The Heartbeat connection remains connected.
- A transition lock prevents nested state transitions and state/configuration mutations during transition callbacks.
- `Destroy()` is allowed from a transition callback. Destruction clears the machine and prevents the transition from continuing normally.

## Examples

See:
- [`Examples/Basic.server.lua`](Examples/Basic.server.lua)
- [`Examples/NPC.server.lua`](Examples/NPC.server.lua)
- [`Examples/PlayerMovement.client.lua`](Examples/PlayerMovement.client.lua)

## Tests

`Tests/RunTests.server.lua` is a standalone assertion-based test runner. Put it in `ServerScriptService`, update the `require` path at the top if needed, and run it in Studio.

The runner intentionally triggers callback errors in a couple of tests. Those warnings are expected; the test runner should still finish with a passing summary.

## Current limitations / design notes

- There is no transition event/signal, transition queue, state duration tracking, pause/resume API, or conditional enter/leave callback yet.
- `CanChange` is a boolean, not a callback.
- Methods are assigned to each machine instance rather than shared through the module metatable.
- The initial state's `OnEnter` runs during construction, before the caller receives the machine reference.
- `AddState` replacement is immediate and does not run lifecycle callbacks.
- Public mutating methods do not return a success boolean; failures are communicated through warnings and the resulting machine state.