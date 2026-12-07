-- Standalone DraxState test runner.
-- Place this Script in ServerScriptService.
-- Adjust the require path to point at your DraxState ModuleScript.
--
-- Some tests intentionally throw inside callbacks. DraxState should warn
-- about those errors; those warnings are expected when the tests pass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DraxState = require(ReplicatedStorage:WaitForChild("DraxState"))

local Passed = 0
local Failed = 0

local function Test(Name: string, Callback: () -> ())
    local Success, ErrorMessage = xpcall(Callback, debug.traceback)

    if Success then
        Passed += 1
        print("[PASS]", Name)
    else
        Failed += 1
        warn("[FAIL]", Name, ErrorMessage)
    end
end

local function Expect(Condition: boolean, Message: string)
    assert(Condition, Message)
end

Test("Constructor and initial state", function()
    local Entered = false

    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnEnter = function(PreviousState)
                Expect(PreviousState == nil, "Initial OnEnter should receive nil")
                Entered = true
            end,
        },
    })

    Expect(Entered, "Initial OnEnter did not run")
    Expect(Machine:GetCurrentState() == "Idle", "Initial state should be Idle")
    Expect(Machine:HasState("Idle"), "Idle should exist")

    Machine:Destroy()
end)

Test("Transition order and previous/current state", function()
    local Events = {}

    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnLeave = function(NextState)
                table.insert(Events, "IdleLeave:" .. tostring(NextState))
            end,
        },
    })

    Machine:AddState("Running", {
        OnEnter = function(PreviousState)
            table.insert(Events, "RunningEnter:" .. tostring(PreviousState))
        end,
    })

    Machine:ChangeState("Running")

    Expect(Machine:GetCurrentState() == "Running", "Current state should be Running")
    Expect(Machine:GetPreviousState() == "Idle", "Previous state should be Idle")
    Expect(Events[1] == "IdleLeave:Running", "OnLeave should run first")
    Expect(Events[2] == "RunningEnter:Idle", "OnEnter should run second")

    Machine:Destroy()
end)

Test("CanChange and forced transition", function()
    local Machine = DraxState.new({
        InitialState = "Locked",
        AutoUpdate = false,
        StateFlags = {
            CanChange = false,
        },
    })

    Machine:AddState("Next", {})
    Machine:ChangeState("Next")
    Expect(Machine:GetCurrentState() == "Locked", "ChangeState should respect CanChange")

    Machine:ForceChangeState("Next")
    Expect(Machine:GetCurrentState() == "Next", "ForceChangeState should bypass CanChange")

    Machine:Destroy()
end)

Test("OnLeave error aborts transition and removal", function()
    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnLeave = function()
                error("Expected test error from OnLeave")
            end,
        },
    })

    Machine:AddState("Running", {})
    Machine:ChangeState("Running")

    Expect(Machine:GetCurrentState() == "Idle", "Failed OnLeave should preserve current state")

    Machine:RemoveState("Idle")
    Expect(Machine:HasState("Idle"), "Failed transition should not remove active state")
    Expect(Machine:GetCurrentState() == "Idle", "Failed removal should preserve current state")

    Machine:Destroy()
end)

Test("OnEnter error does not roll back transition", function()
    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
    })

    Machine:AddState("BrokenEnter", {
        OnEnter = function()
            error("Expected test error from OnEnter")
        end,
    })

    Machine:ChangeState("BrokenEnter")
    Expect(Machine:GetCurrentState() == "BrokenEnter", "OnEnter error should not roll back transition")

    Machine:AddState("Next", {})
    Machine:ChangeState("Next")
    Expect(Machine:GetCurrentState() == "Next", "Machine should remain usable after OnEnter error")

    Machine:Destroy()
end)

Test("Nested transition is rejected", function()
    local Machine
    Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnLeave = function()
                Machine:ChangeState("Running")
            end,
        },
    })

    Machine:AddState("Running", {})
    Machine:AddState("Jumping", {})

    Machine:ChangeState("Jumping")
    Expect(Machine:GetCurrentState() == "Jumping", "Outer transition should complete")

    Machine:Destroy()
end)

Test("Removing active state uses configured fallback", function()
    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        ChangeStateOnRemove = true,
    })

    Machine:AddState("Running", {})
    Machine:ChangeState("Running")
    Machine:RemoveState("Running")

    Expect(Machine:GetCurrentState() == "Idle", "Should return to initial state")
    Expect(not Machine:HasState("Running"), "Removed state should no longer exist")

    Machine:Destroy()
end)

Test("Removing active state without fallback", function()
    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        ChangeStateOnRemove = false,
    })

    Machine:RemoveState("Idle")

    Expect(Machine:GetCurrentState() == nil, "Current state should become nil")
    Expect(not Machine:HasState("Idle"), "Idle should be removed")

    Machine:Destroy()
end)

Test("Manual Update invokes active state's callback", function()
    local ReceivedDeltaTime = nil

    local Machine = DraxState.new({
        InitialState = "Updating",
        AutoUpdate = false,
        StateFlags = {
            OnUpdate = function(DeltaTime)
                ReceivedDeltaTime = DeltaTime
            end,
        },
    })

    Machine:Update(0.25)
    Expect(ReceivedDeltaTime == 0.25, "Update should pass through DeltaTime")

    Machine:Destroy()
end)

Test("AutoUpdate can be disabled and re-enabled", function()
    local Count = 0

    local Machine = DraxState.new({
        InitialState = "Updating",
        AutoUpdate = true,
        StateFlags = {
            OnUpdate = function()
                Count += 1
            end,
        },
    })

    task.wait(0.15)
    Expect(Count > 0, "Heartbeat should invoke OnUpdate")

    Machine:ChangeFlags({ AutoUpdate = false })
    local CountWhenDisabled = Count
    task.wait(0.15)
    Expect(Count == CountWhenDisabled, "OnUpdate should stop after disabling AutoUpdate")

    Machine:ChangeFlags({ AutoUpdate = true })
    task.wait(0.15)
    Expect(Count > CountWhenDisabled, "OnUpdate should resume after re-enabling AutoUpdate")

    Machine:Destroy()
end)

Test("Destroy during OnLeave prevents transition", function()
    local Machine
    Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnLeave = function()
                Machine:Destroy()
            end,
        },
    })

    Machine:AddState("Next", {})
    Machine:ChangeState("Next")

    Expect(Machine:GetCurrentState() == nil, "Destroyed machine should have no current state")
    Expect(not Machine:HasState("Next"), "Destroy should clear all states")
end)

Test("Methods after destruction are harmless", function()
    local EnterCount = 0
    local Machine = DraxState.new({
        InitialState = "Idle",
        AutoUpdate = false,
        StateFlags = {
            OnEnter = function()
                EnterCount += 1
            end,
        },
    })

    Machine:Destroy()
    Machine:AddState("New", {})
    Machine:RemoveState("Idle")
    Machine:ChangeState("Idle")
    Machine:ForceChangeState("Idle")
    Machine:ChangeFlags({ InitialState = "New" })
    Machine:Update(0.1)

    Expect(Machine:GetCurrentState() == nil, "Destroyed machine should remain without current state")
    Expect(not Machine:HasState("Idle"), "Destroyed machine should have no states")
    Expect(EnterCount == 1, "No callback should run after destruction")
end)

print(string.format(
    "DraxState tests finished: %d passed, %d failed.",
    Passed,
    Failed
))

assert(Failed == 0, string.format("%d DraxState test(s) failed.", Failed))
