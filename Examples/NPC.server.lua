-- Illustrative NPC state machine.
-- This example assumes an NPC Model named "NPC" exists in Workspace,
-- with a Humanoid and HumanoidRootPart.
-- Place this Script in ServerScriptService and adjust the require path.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DraxState = require(ReplicatedStorage:WaitForChild("DraxState"))
local NPC = workspace:WaitForChild("NPC")
local Humanoid = NPC:WaitForChild("Humanoid")
local Root = NPC:WaitForChild("HumanoidRootPart")

local DETECTION_RANGE = 45
local ATTACK_RANGE = 5
local PATROL_POINTS = {
    workspace:WaitForChild("PatrolPoint1"),
    workspace:WaitForChild("PatrolPoint2"),
}

local Target: Player? = nil
local PatrolIndex = 1
local AttackCooldown = 1.5
local LastAttack = 0

local function FindNearestPlayer(): (Player?, number)
    local NearestPlayer: Player? = nil
    local NearestDistance = DETECTION_RANGE

    for _, Player in Players:GetPlayers() do
        local Character = Player.Character
        local TargetRoot = Character and Character:FindFirstChild("HumanoidRootPart")
        local TargetHumanoid = Character and Character:FindFirstChildOfClass("Humanoid")

        if TargetRoot and TargetHumanoid and TargetHumanoid.Health > 0 then
            local Distance = (TargetRoot.Position - Root.Position).Magnitude

            if Distance < NearestDistance then
                NearestDistance = Distance
                NearestPlayer = Player
            end
        end
    end

    return NearestPlayer, NearestDistance
end

local function GetTargetRoot(): BasePart?
    local Character = Target and Target.Character
    local TargetRoot = Character and Character:FindFirstChild("HumanoidRootPart")

    if TargetRoot and TargetRoot:IsA("BasePart") then
        return TargetRoot
    end

    return nil
end

local Machine = DraxState.new({
    InitialState = "Idle",
    AutoUpdate = true,
})

Machine:AddState("Idle", {
    OnEnter = function()
        Humanoid:MoveTo(Root.Position)
    end,

    OnUpdate = function()
        local NearestPlayer = FindNearestPlayer()
        if NearestPlayer then
            Target = NearestPlayer
            Machine:ChangeState("Chase")
        end
    end,
})

Machine:AddState("Patrol", {
    OnEnter = function()
        Humanoid:MoveTo(PATROL_POINTS[PatrolIndex].Position)
    end,

    OnUpdate = function()
        local NearestPlayer = FindNearestPlayer()
        if NearestPlayer then
            Target = NearestPlayer
            Machine:ChangeState("Chase")
            return
        end

        local Destination = PATROL_POINTS[PatrolIndex]
        if (Destination.Position - Root.Position).Magnitude < 4 then
            PatrolIndex = (PatrolIndex % #PATROL_POINTS) + 1
            Humanoid:MoveTo(PATROL_POINTS[PatrolIndex].Position)
        end
    end,
})

Machine:AddState("Chase", {
    OnUpdate = function()
        local TargetRoot = GetTargetRoot()
        if not TargetRoot then
            Target = nil
            Machine:ChangeState("Patrol")
            return
        end

        local Distance = (TargetRoot.Position - Root.Position).Magnitude
        if Distance > DETECTION_RANGE * 1.5 then
            Target = nil
            Machine:ChangeState("Patrol")
        elseif Distance <= ATTACK_RANGE then
            Machine:ChangeState("Attack")
        else
            Humanoid:MoveTo(TargetRoot.Position)
        end
    end,
})

Machine:AddState("Attack", {
    OnEnter = function()
        Humanoid:MoveTo(Root.Position)
    end,

    OnUpdate = function()
        local TargetRoot = GetTargetRoot()
        if not TargetRoot then
            Target = nil
            Machine:ChangeState("Patrol")
            return
        end

        local Distance = (TargetRoot.Position - Root.Position).Magnitude
        if Distance > ATTACK_RANGE * 1.25 then
            Machine:ChangeState("Chase")
            return
        end

        if os.clock() - LastAttack >= AttackCooldown then
            LastAttack = os.clock()
            local Character = Target and Target.Character
            local TargetHumanoid = Character and Character:FindFirstChildOfClass("Humanoid")

            if TargetHumanoid then
                TargetHumanoid:TakeDamage(10)
            end
        end
    end,
})

-- Start in Patrol after all states have been registered.
Machine:ChangeState("Patrol")

Humanoid.Died:Connect(function()
    Machine:Destroy()
end)
