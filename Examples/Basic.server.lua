-- Basic DraxState example.
-- Place this Script in ServerScriptService and adjust the require path.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DraxState = require(ReplicatedStorage:WaitForChild("DraxState"))

local Machine = DraxState.new({
    InitialState = "Idle",
    AutoUpdate = true,

    StateFlags = {
        OnEnter = function(PreviousState)
            print("Entered Idle from:", PreviousState)
        end,

        OnUpdate = function(DeltaTime)
            -- Keep this lightweight; it runs every Heartbeat.
        end,

        OnLeave = function(NextState)
            print("Leaving Idle for:", NextState)
        end,
    },
})

Machine:AddState("Running", {
    OnEnter = function(PreviousState)
        print("Entered Running from:", PreviousState)
    end,

    OnLeave = function(NextState)
        print("Leaving Running for:", NextState)
    end,
})

Machine:ChangeState("Running")
print("Current:", Machine:GetCurrentState())
print("Previous:", Machine:GetPreviousState())

-- Clean up when this example is finished.
task.delay(3, function()
    Machine:Destroy()
end)
