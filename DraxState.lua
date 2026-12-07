--!strict

export type StateFlags = {
	OnEnter: ((PreviousState: string?) -> ())?,
	OnUpdate: ((DeltaTime: number?) -> ())?,
	OnLeave: ((NextState: string?) -> ())?,

	CanChange: boolean?
}

export type MachineFlags = {
	InitialState: string?,
	StateFlags: StateFlags?,
	ChangeStateOnRemove: boolean?,
	AutoUpdate: boolean?,
}

export type MachineSettings = {
	InitialState: string?,
	ChangeStateOnRemove: boolean,
	AutoUpdate: boolean,
}

export type State = {
	OnEnter: ((PreviousState: string?) -> ())?,
	OnUpdate: ((DeltaTime: number?) -> ())?,
	OnLeave: ((NextState: string?) -> ())?,

	CanChange: boolean
}

type States = {[string]: State}

const RunService = game:GetService("RunService")

local DraxState = {}
DraxState.__index = DraxState

local function ExecuteCallback(Callback: (...any) -> (), ...: any): boolean
	local Success, ErrorMessage = xpcall(Callback, debug.traceback, ...)

	if not Success then
		warn(ErrorMessage)
	end
	
	return Success
end

local function CreateState(Flags: StateFlags?): State
	local NewState: State = {
		OnEnter = nil,
		OnUpdate = nil,
		OnLeave = nil,
		CanChange = true
	}

	if type(Flags) ~= "table" then
		return NewState
	end

	if type(Flags.OnEnter) == "function" then
		NewState.OnEnter = Flags.OnEnter
	end

	if type(Flags.OnUpdate) == "function" then
		NewState.OnUpdate = Flags.OnUpdate
	end

	if type(Flags.OnLeave) == "function" then
		NewState.OnLeave = Flags.OnLeave
	end

	if type(Flags.CanChange) == "boolean" then
		NewState.CanChange = Flags.CanChange
	end

	return NewState
end

---------------------------------
-- ِDraxState.New:
-- Generates a new State Machine.
---------------------------------
-- @param Flags - Basically Configs of Machine.
-- / Flags.InitialState /: Sets Default State (Default value: nil)(Invalid InitialState values are ignored).
-- / Flags.StateFlags /: Sets Flags of First State (Invalid InitialState values are ignored.)(Check State Flags on AddState).
-- / Flags.ChangeStateOnRemove /: when removing state if CurrentState is being Removed it will change to InitialState (Default value: true).
-- / Flags.AutoUpdate /: determines that either State Update happens Manually or AutoMatically.
-- If value is true you can still use Update() (Default value: true).
---------------------------------
-- @return - a StateMachine.
---------------------------------
function DraxState.new(StarterFlags: MachineFlags?)
	local self = setmetatable({}, DraxState)
	
	local AllStates: States = {}
	local CurrentState: string? = nil
	local PreviousState: string? = nil
	local Destroyed = false
	local IsTransitioning = false
	local MachineSettings: MachineSettings = {
		InitialState = nil,
		ChangeStateOnRemove = true,
		AutoUpdate = true
	}
	local Connection: RBXScriptConnection? 
	
	local function ConnectHeartbeat()
		if Destroyed or Connection then
			return
		end

		Connection = RunService.Heartbeat:Connect(function(DeltaTime)
			if Destroyed then
				return
			end
			
			if not IsTransitioning and CurrentState and AllStates[CurrentState] then
				local OnUpdate = AllStates[CurrentState].OnUpdate

				if OnUpdate then
					ExecuteCallback(OnUpdate, DeltaTime)
				end
			end
		end)
	end

	---------------------------------
	-- self:ChangeFlags:
	-- Changes the configuration flags of the State Machine.
	---------------------------------
	-- @param Flags - New Flags of Machine.
	-- / Flags.InitialState /: Sets Default State (Default value: nil)(Invalid InitialState values are ignored).
	-- / Flags.StateFlags /: Sets Flags of First State (Invalid InitialState values are ignored.)(Check State Flags on AddState)
	-- (will be ignored if InitialState exists.)
	-- / Flags.ChangeStateOnRemove /: when removing state if CurrentState is being Removed it will change to InitialState (Default value: true).
	-- / Flags.AutoUpdate /: determines that either State Update happens Manually or AutoMatically (Default value: true).
	---------------------------------
	function self:ChangeFlags(Flags: MachineFlags?)
		if IsTransitioning then
			warn("Cannot change machine flags while a transition is running.")
			return
		end
		
		if Destroyed then
			warn(string.format("[%s] This Machine Is Destroyed and has no use.", script.Name))
			return
		end

		if type(Flags) ~= "table" then
			return
		end

		if Flags.InitialState ~= nil then
			if type(Flags.InitialState) == "string" and Flags.InitialState ~= "" then
				local InitialState = Flags.InitialState

				if not AllStates[InitialState] then
					AllStates[InitialState] = CreateState(Flags.StateFlags)
				end

				MachineSettings.InitialState = InitialState
			else
				warn(string.format("[%s] InitialState must be a non-empty string.", script.Name))
			end
		end

		if type(Flags.ChangeStateOnRemove) == "boolean" then
			MachineSettings.ChangeStateOnRemove = Flags.ChangeStateOnRemove
		end

		if type(Flags.AutoUpdate) == "boolean" then
			MachineSettings.AutoUpdate = Flags.AutoUpdate

			if MachineSettings.AutoUpdate then
				ConnectHeartbeat()
			elseif Connection then
				Connection:Disconnect()
				Connection = nil
			end
		end
	end
	
	self:ChangeFlags(StarterFlags)
	
	if MachineSettings.AutoUpdate then
		ConnectHeartbeat()
	end
	
	CurrentState = MachineSettings.InitialState

	if CurrentState and AllStates[CurrentState] then
		local OnEnter = AllStates[CurrentState].OnEnter

		if OnEnter then
			ExecuteCallback(OnEnter, PreviousState)
		end
	end

	---------------------------------
	-- self:GetCurrentState:
	-- Returns current state of Machine.
	---------------------------------
	-- @return - Current State of machine.
	---------------------------------
	function self:GetCurrentState(): string?
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return nil
		end
		
		return CurrentState
	end
	
	---------------------------------
	-- self:GetPreviousState:
	-- Returns Previous state of Machine.
	---------------------------------
	-- @return - Previous State of machine.
	---------------------------------
	function self:GetPreviousState(): string?
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return nil
		end
		
		return PreviousState
	end
	
	---------------------------------
	-- self:HasState:
	-- Checks if a state exists in the Machine.
	---------------------------------
	-- @param - State - Name of State.
	---------------------------------
	-- @return - boolean Value.
	---------------------------------
	function self:HasState(State: string): boolean
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return false
		end
		
		if type(State) == "string" then
			if AllStates[State] then
				return true
			else
				
				local WarnMessage = string.format("[%s]: Did not found \"State\". STATE: %s", script.Name, State)
				warn(WarnMessage)
				return false
			end
		else
			local WarnMessage = string.format("[%s]: Type of \"State\" is not string. TYPE: %s", script.Name, type(State))
			warn(WarnMessage)
			return false
		end
	end
	
	---------------------------------
	-- self:AddState:
	-- Adds a New state or Replaces Flags of One That Exists.
	---------------------------------
	-- @param State - Name of State.
	-- -
	-- @param StateFlags - Configs of the State.
	-- / StateFlags.OnEnter /: Sets the function that will called when entering this state (Will pass the PreviousState).
	-- / StateFlags.OnUpdate /: Sets the function that will called while this state (Will pass DeltaTime).
	-- / StateFlags.OnLeave /: Sets the function that will called when leaving this state (Will pass the NextState).
	-- / StateFlags.CanChange /: Will determine if you can change State on This State (Unless it's ForceChange).
	---------------------------------
	function self:AddState(State: string, StateFlags: StateFlags?)
		if IsTransitioning then
			warn("Cannot add or replace a state while a transition is running.")
			return
		end
		
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		if type(State) == "string" then
			if State == "" then
				local WarnMessage = string.format("[%s]: \"State\" is just an Empty string.", script.Name)
				warn(WarnMessage)
				return
			end
			
			AllStates[State] = CreateState(StateFlags)
		else
			local WarnMessage = string.format("[%s]: Type of \"State\" is not string. TYPE: %s", script.Name, type(State))
			warn(WarnMessage)
		end
	end
	
	
	local function TransitionTo(NewState: string?): boolean
		if IsTransitioning then
			warn("Cannot transition while another transition is running.")
			return false
		end

		IsTransitioning = true

		local OldState = CurrentState
		local Success = true

		if OldState and AllStates[OldState] then
			local OnLeave = AllStates[OldState].OnLeave

			if OnLeave then
				Success = ExecuteCallback(OnLeave, NewState)
			end
		end

		if not Success or Destroyed then
			IsTransitioning = false
			return false
		end

		PreviousState = OldState
		CurrentState = NewState

		if NewState and AllStates[NewState] then
			local OnEnter = AllStates[NewState].OnEnter

			if OnEnter then
				ExecuteCallback(OnEnter, OldState)
			end
		end

		IsTransitioning = false

		return not Destroyed
	end
	
	---------------------------------
	-- self:RemoveState:
	-- Removes an existing state.
	---------------------------------
	-- @param State - Name of State.
	---------------------------------
	function self:RemoveState(State: string)
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		if IsTransitioning then
			warn("Cannot remove a state while a transition is running.")
			return
		end
		
		if type(State) == "string" then
			if AllStates[State] then
				if State == CurrentState then
					local NewState = nil

					if MachineSettings.ChangeStateOnRemove then
						NewState = MachineSettings.InitialState

						if NewState == State or (NewState and not AllStates[NewState]) then
							NewState = nil
						end
					end
					
					if not TransitionTo(NewState) then
						return
					end
					
					if MachineSettings.InitialState == State then
						MachineSettings.InitialState = nil
					end
				elseif MachineSettings.InitialState == State then
					MachineSettings.InitialState = nil
				end

				AllStates[State] = nil
			else
				local WarnMessage = string.format("[%s]: Did not found \"State\". STATE: %s", script.Name, State)
				warn(WarnMessage)
			end
		else
			local WarnMessage = string.format("[%s]: Type of \"State\" is not string. TYPE: %s", script.Name, type(State))
			warn(WarnMessage)
		end
	end
	
	---------------------------------
	-- self:ForceChangeState:
	-- Forces Machine to change state.
	---------------------------------
	-- @param NewState - Name of New State.
	---------------------------------
	function self:ForceChangeState(NewState: string)
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		if type(NewState) == "string" then
			if AllStates[NewState] then
				if CurrentState == NewState then
					return
				end
				
				TransitionTo(NewState)
			else
				local WarnMessage = string.format("[%s]: Did not found \"State\". STATE: %s", script.Name, NewState)
				warn(WarnMessage)
			end
		else
			local WarnMessage = string.format("[%s]: Type of \"NewState\" is not string. TYPE: %s", script.Name, type(NewState))
			warn(WarnMessage)
		end
	end
	
	---------------------------------
	-- self:ChangeState:
	-- Changes the state of machine.
	---------------------------------
	-- @param NewState - Name of New State.
	---------------------------------
	function self:ChangeState(NewState: string)
		if IsTransitioning then
			warn("Cannot change state while a transition is running.")
			return
		end
		
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		if type(NewState) == "string" then
			if AllStates[NewState] then
				if CurrentState == NewState then
					return
				end
				
				if CurrentState then
					if  AllStates[CurrentState] 
						and AllStates[CurrentState].CanChange == true then
						
						TransitionTo(NewState)
					else
						local WarnMessage = string.format("[%s]: Can not Change \"CurrentState\" (Use ForceChange To change State). STATE: %s", script.Name, NewState)
						warn(WarnMessage)
					end
				else
					TransitionTo(NewState)
				end
			else
				local WarnMessage = string.format("[%s]: Did not found \"State\". STATE: %s", script.Name, NewState)
				warn(WarnMessage)
			end
		else
			local WarnMessage = string.format("[%s]: Type of \"NewState\" is not string. TYPE: %s", script.Name, type(NewState))
			warn(WarnMessage)
		end
	end

	---------------------------------
	-- self:Update:
	-- calls function of StateFlags "OnUpdate" (if CurrentState has OnUodate Flag).
	---------------------------------
	function self:Update(DeltaTime: number?)
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		if not IsTransitioning and CurrentState and AllStates[CurrentState] then
			local OnUpdate = AllStates[CurrentState].OnUpdate

			if OnUpdate then
				ExecuteCallback(OnUpdate, DeltaTime)
			end
		end
	end
	
	---------------------------------
	-- self:Destroy:
	-- Destroys the StateMachine.
	---------------------------------
	function self:Destroy()
		if Destroyed then
			local WarnMessage = string.format("[%s] This Machine Is Destroyed and has no use.", script.Name)
			warn(WarnMessage)
			return
		end
		
		table.clear(AllStates)
		table.clear(MachineSettings)
		
		CurrentState = nil
		PreviousState = nil
		
		if Connection then
			Connection:Disconnect()
			Connection = nil
		end
		
		Destroyed = true
	end
	
	return self
end


return DraxState
