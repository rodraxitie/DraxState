-- Illustrative player movement state machine.
-- Place this LocalScript in StarterPlayerScripts and adjust the require path.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local DraxState = require(ReplicatedStorage:WaitForChild("DraxState"))
local Player = Players.LocalPlayer

local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")

local SprintHeld = false
local WALK_SPEED = 16
local RUN_SPEED = 24

local Machine = DraxState.new({
    AutoUpdate = true,
})

Machine:AddState("Idle", {
    OnEnter = function()
        Humanoid.WalkSpeed = WALK_SPEED
    end,

    OnUpdate = function()
        if Humanoid.MoveDirection.Magnitude > 0 then
            Machine:ChangeState(if SprintHeld then "Running" else "Walking")
        end
    end,
})

Machine:AddState("Walking", {
    OnEnter = function()
        Humanoid.WalkSpeed = WALK_SPEED
    end,

    OnUpdate = function()
        if Humanoid.MoveDirection.Magnitude == 0 then
            Machine:ChangeState("Idle")
        elseif SprintHeld then
            Machine:ChangeState("Running")
        end
    end,
})

Machine:AddState("Running", {
    OnEnter = function()
        Humanoid.WalkSpeed = RUN_SPEED
    end,

    OnUpdate = function()
        if Humanoid.MoveDirection.Magnitude == 0 then
            Machine:ChangeState("Idle")
        elseif not SprintHeld then
            Machine:ChangeState("Walking")
        end
    end,
})

-- Activate Idle after all state definitions have been registered.
Machine:ChangeState("Idle")

UserInputService.InputBegan:Connect(function(Input, GameProcessed)
    if GameProcessed then
        return
    end

    if Input.KeyCode == Enum.KeyCode.LeftShift then
        SprintHeld = true
    end
end)

UserInputService.InputEnded:Connect(function(Input)
    if Input.KeyCode == Enum.KeyCode.LeftShift then
        SprintHeld = false
    end
end)

Humanoid.Died:Connect(function()
    Machine:Destroy()
end)

Player.CharacterAdded:Connect(function(NewCharacter)
    -- This example creates one machine for one character.
    -- For respawning support, recreate the machine and reconnect character events.
    Machine:Destroy()
end)
