--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local LocomotionAnimator = require(ReplicatedStorage.Client.Components.Animator.LocomotionAnimator)

local MovementController = {}
MovementController.__index = MovementController

type ConnectionList = { RBXScriptConnection }

local function disconnectList(list: ConnectionList)
	for _, c in ipairs(list) do pcall(function() c:Disconnect() end) end
	table.clear(list)
end

local function bind(list: ConnectionList, c: RBXScriptConnection)
	table.insert(list, c)
end

local function approach(current: number, target: number, delta: number): number
	if current < target then return math.min(current + delta, target)
	elseif current > target then return math.max(current - delta, target) end
	return target
end

local function runHeld(self): boolean
	return self.Ctx ~= nil and self.Ctx.Input ~= nil and self.Ctx.Input.RunHeld == true
end

local function m1Held(self): boolean
	return self.Ctx ~= nil and self.Ctx.Input ~= nil and self.Ctx.Input.M1Held == true
end

local function m2Held(self): boolean
	return self.Ctx ~= nil and self.Ctx.Input ~= nil and self.Ctx.Input.M2Held == true
end

function MovementController.new(ctx)
	return setmetatable({
		Ctx = ctx,
		Player = Players.LocalPlayer,
		Character = nil :: Model?,
		Humanoid = nil :: Humanoid?,
		HRP = nil :: BasePart?,
		Locomotion = nil :: any,
		GeneralConns = {} :: ConnectionList,
		CharacterConns = {} :: ConnectionList,
		InAir = false,
		LastLandClock = 0,
		CurrentSpeed = MovementConfig.Speed.BaseWalkSpeed,
		FlowActive = false,
		BurstActive = false,
		BurstEndsAt = 0,
		WasMovingLastFrame = false,
	}, MovementController)
end

function MovementController:_cleanupCharacter()
	disconnectList(self.CharacterConns)
	if self.Locomotion then self.Locomotion:Destroy(); self.Locomotion = nil end
	self.Character = nil
	self.Humanoid = nil
	self.HRP = nil
	self.InAir = false
	self.LastLandClock = 0
	self.CurrentSpeed = MovementConfig.Speed.BaseWalkSpeed
	self.FlowActive = false
	self.BurstActive = false
	self.BurstEndsAt = 0
	self.WasMovingLastFrame = false
end

function MovementController:_setFlowActive(active: boolean)
	self.FlowActive = active
	if not active then self.BurstActive = false; self.BurstEndsAt = 0 end
end

function MovementController:TriggerBurst(): boolean
	if not MovementConfig.Burst.Enabled then return false end
	local hum = self.Humanoid
	if not hum or hum.Health <= 0 then return false end
	if not runHeld(self) or not m2Held(self) or not m1Held(self) then return false end
	if hum.MoveDirection.Magnitude <= MovementConfig.MoveEpsilon then return false end

	self.CurrentSpeed = math.clamp(MovementConfig.Burst.BurstSpeed, MovementConfig.Speed.BaseWalkSpeed, MovementConfig.Speed.MaxRunSpeed)
	self.BurstActive = true
	self.BurstEndsAt = os.clock() + math.max(MovementConfig.Burst.MinDuration, 0)
	self:_setFlowActive(true)
	return true
end

function MovementController:BreakFlow()
	self:_setFlowActive(false)
	self.CurrentSpeed = math.min(self.CurrentSpeed, MovementConfig.Flow.FailSpeedDrop)
end

function MovementController:_shouldLoseFlow(moving: boolean): boolean
	if not self.FlowActive then return false end
	if not runHeld(self) then return true end
	if MovementConfig.Flow.LoseOnStop and not moving then return true end
	if MovementConfig.Flow.LoseInAirIfNoChain and self.InAir then return true end
	return false
end

function MovementController:_resolveBurst()
	if not self.BurstActive then return end
	if os.clock() < self.BurstEndsAt then return end
	self.BurstActive = false
end

function MovementController:_getRunTargetSpeed(): number
	if self.FlowActive then
		return math.clamp(MovementConfig.Speed.AcceleratedRunSpeed, MovementConfig.Speed.BaseRunSpeed, MovementConfig.Speed.MaxRunSpeed)
	end
	return MovementConfig.Speed.BaseRunSpeed
end

function MovementController:_updateSpeed(dt: number, moving: boolean)
	local hum = self.Humanoid
	if not hum then return end

	local targetSpeed: number
	if moving then
		if runHeld(self) then
			if self.FlowActive or self.BurstActive then
				targetSpeed = self:_getRunTargetSpeed()
			else
				if self.CurrentSpeed < MovementConfig.Acceleration.InitialRunSpeed then
					self.CurrentSpeed = MovementConfig.Acceleration.InitialRunSpeed
				end
				targetSpeed = MovementConfig.Speed.BaseRunSpeed
			end
		else
			targetSpeed = MovementConfig.Speed.BaseWalkSpeed
		end
	else
		targetSpeed = 0
	end

	local accelRate = MovementConfig.Acceleration.GroundAccelRate
	local decelRate = MovementConfig.Acceleration.GroundDecelRate
	local idleDecelRate = MovementConfig.Acceleration.IdleDecelRate

	if moving then
		if self.CurrentSpeed < targetSpeed then
			self.CurrentSpeed = approach(self.CurrentSpeed, targetSpeed, accelRate * dt)
		else
			self.CurrentSpeed = approach(self.CurrentSpeed, targetSpeed, decelRate * dt)
		end
	else
		self.CurrentSpeed = approach(self.CurrentSpeed, targetSpeed, idleDecelRate * dt)
	end

	self.CurrentSpeed = math.clamp(self.CurrentSpeed, 0, MovementConfig.Speed.MaxRunSpeed)
	hum.WalkSpeed = math.max(self.CurrentSpeed, if moving then MovementConfig.Speed.BaseWalkSpeed else 0)
end

function MovementController:_step(dt: number)
	local hum = self.Humanoid
	local locomotion = self.Locomotion
	if not hum or not locomotion then return end
	if hum.Health <= 0 then return end

	local char = self.Character
	if char and char:GetAttribute("WallRunActive") == true then
		hum.WalkSpeed = 0
		locomotion:Update()
		return
	end

	if char and char:GetAttribute("Dashing") == true then
		locomotion:Update()
		return
	end

	local moving = hum.MoveDirection.Magnitude > MovementConfig.MoveEpsilon
	self:_resolveBurst()
	if self:_shouldLoseFlow(moving) then self:BreakFlow() end
	self:_updateSpeed(dt, moving)
	self.WasMovingLastFrame = moving
	locomotion:Update()
end

function MovementController:_AttachCharacter(char: Model)
	self:_cleanupCharacter()

	self.Character = char
	self.Humanoid = char:WaitForChild("Humanoid") :: Humanoid
	self.HRP = char:WaitForChild("HumanoidRootPart") :: BasePart

	if MovementConfig.DisableDefaultAnimate then
		local animate = char:FindFirstChild("Animate")
		if animate then (animate :: any).Disabled = true end
	end

	self.Locomotion = LocomotionAnimator.new(self.Player)
	self.InAir = false
	self.LastLandClock = os.clock()
	self.CurrentSpeed = MovementConfig.Speed.BaseWalkSpeed
	self.FlowActive = false
	self.BurstActive = false
	self.BurstEndsAt = 0
	self.WasMovingLastFrame = false

	bind(self.CharacterConns, self.Humanoid.StateChanged:Connect(function(_, newState)
		if newState == Enum.HumanoidStateType.Jumping
			or newState == Enum.HumanoidStateType.Freefall
			or newState == Enum.HumanoidStateType.FallingDown then
			self.InAir = true
			return
		end
		if newState == Enum.HumanoidStateType.Landed then
			self.InAir = false
			self.LastLandClock = os.clock()
		end
	end))

	bind(self.CharacterConns, RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end))
end

function MovementController:Start()
	bind(self.GeneralConns, self.Player.CharacterAdded:Connect(function(char)
		self:_AttachCharacter(char)
	end))
	bind(self.GeneralConns, self.Player.CharacterRemoving:Connect(function()
		self:_cleanupCharacter()
	end))
	if self.Player.Character then
		self:_AttachCharacter(self.Player.Character)
	end
end

function MovementController:Destroy()
	disconnectList(self.GeneralConns)
	self:_cleanupCharacter()
end

return MovementController
