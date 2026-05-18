--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)
local Packets = require(ReplicatedStorage.Shared.Net.Packets)
local StateDefs = require(ReplicatedStorage.Shared.State.StateDefs)

local DashController = {}
DashController.__index = DashController

type DashState = {
	Active: boolean,
	EndsAt: number,
	Direction: string,
	InAir: boolean,
	Accelerated: boolean,
	Velocity: Vector3,
	Duration: number,
	PreservedVelocity: Vector3,
	PreservedCurrentSpeed: number,
	PreservedFlowActive: boolean,
}

local function now(): number
	return os.clock()
end

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function safeUnit(v: Vector3): Vector3
	local m = v.Magnitude
	if m <= 1e-5 then return Vector3.zero end
	return v / m
end

local function getHumanoid(char: Model): Humanoid?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum:IsA("Humanoid") then return hum end
	return nil
end

local function getRoot(char: Model): BasePart?
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then return hrp end
	return nil
end

function DashController.new(ctx)
	return setmetatable({
		Ctx = ctx,
		Player = Players.LocalPlayer,
		Conn = nil :: RBXScriptConnection?,
		State = {
			Active = false,
			EndsAt = 0,
			Direction = "Forward",
			InAir = false,
			Accelerated = false,
			Velocity = Vector3.zero,
			Duration = 0,
			PreservedVelocity = Vector3.zero,
			PreservedCurrentSpeed = 0,
			PreservedFlowActive = false,
		} :: DashState,
		LastGroundDashAt = 0,
		LastAirDashAt = 0,
	}, DashController)
end

function DashController:_getDashDirection(hum: Humanoid, hrp: BasePart): string
	local moveDir = hum.MoveDirection
	if moveDir.Magnitude <= MovementConfig.MoveEpsilon then return "Forward" end

	local localDir = hrp.CFrame:VectorToObjectSpace(moveDir.Unit)
	local x = localDir.X
	local z = localDir.Z

	if -z >= math.abs(x) then return "Forward" end
	if z >= math.abs(x) then return "Back" end
	if x < 0 then return "Left" end
	return "Right"
end

function DashController:_getAirDashLookDirection(): Vector3
	local camera = Workspace.CurrentCamera
	if not camera then return Vector3.zAxis end
	local look = camera.CFrame.LookVector
	if look.Magnitude <= 1e-5 then return Vector3.zAxis end
	return look.Unit
end

function DashController:_buildVelocity(direction: string, inAir: boolean, hrp: BasePart, preservedVelocity: Vector3): (Vector3, number)
	local forward = safeUnit(flatten(hrp.CFrame.LookVector))
	local right = safeUnit(flatten(hrp.CFrame.RightVector))

	local dashVelocity: Vector3
	local duration: number

	if inAir then
		local lookDir = self:_getAirDashLookDirection()
		dashVelocity = lookDir * MovementConfig.Dash.Air.ForwardSpeed
		duration = MovementConfig.Dash.Air.Duration
		if MovementConfig.Dash.PreserveMomentum then
			dashVelocity += preservedVelocity * (MovementConfig.Dash.Air.MomentumCarryFactor or MovementConfig.Dash.MomentumCarryFactor or 0.2)
		end
		return dashVelocity, duration
	end

	if direction == "Back" then
		dashVelocity = -forward * MovementConfig.Dash.Ground.BackSpeed
	elseif direction == "Left" then
		dashVelocity = -right * MovementConfig.Dash.Ground.SideSpeed
	elseif direction == "Right" then
		dashVelocity = right * MovementConfig.Dash.Ground.SideSpeed
	else
		dashVelocity = forward * MovementConfig.Dash.Ground.ForwardSpeed
	end
	duration = MovementConfig.Dash.Ground.Duration

	if MovementConfig.Dash.PreserveMomentum then
		dashVelocity += flatten(preservedVelocity) * (MovementConfig.Dash.Ground.MomentumCarryFactor or MovementConfig.Dash.MomentumCarryFactor or 0.35)
	end

	return dashVelocity, duration
end

function DashController:_canDash(hum: Humanoid, inAir: boolean): boolean
	if not MovementConfig.Dash.Enabled then return false end
	if self.State.Active then return false end
	if hum.Health <= 0 then return false end

	local t = now()
	if inAir then return t - self.LastAirDashAt >= MovementConfig.Dash.Air.Cooldown end
	return t - self.LastGroundDashAt >= MovementConfig.Dash.Ground.Cooldown
end

function DashController:_setDashAttrs(char, active, direction, inAir, accelerated, dashEndAt, dashAnimEndAt)
	char:SetAttribute(StateDefs.Keys.Dashing, active)
	char:SetAttribute(StateDefs.Keys.DashDirection, direction)
	char:SetAttribute(StateDefs.Keys.DashInAir, inAir)
	char:SetAttribute(StateDefs.Keys.DashAccelerated, accelerated)
	char:SetAttribute(StateDefs.Keys.DashEndAt, dashEndAt)
	char:SetAttribute("DashAnimEndAt", dashAnimEndAt)
end

function DashController:_startDash(direction, inAir, accelerated, velocity, duration, preservedVelocity, preservedCurrentSpeed, preservedFlowActive)
	local char = self.Player.Character
	if not char then return end
	local hrp = getRoot(char)
	if not hrp then return end

	self.State.Active = true
	self.State.EndsAt = now() + duration
	self.State.Direction = direction
	self.State.InAir = inAir
	self.State.Accelerated = accelerated
	self.State.Velocity = velocity
	self.State.Duration = duration
	self.State.PreservedVelocity = preservedVelocity
	self.State.PreservedCurrentSpeed = preservedCurrentSpeed
	self.State.PreservedFlowActive = preservedFlowActive

	if inAir then self.LastAirDashAt = now()
	else self.LastGroundDashAt = now() end

	local dashAnimEndAt = now() + (MovementConfig.Dash.AnimDuration or duration)
	self:_setDashAttrs(char, true, direction, inAir, accelerated, self.State.EndsAt, dashAnimEndAt)
	hrp.AssemblyLinearVelocity = velocity

	Packets.DashRequest.send({
		kind = "Dash",
		direction = direction,
		inAir = inAir,
		accelerated = accelerated,
	})
end

function DashController:_stopDash()
	local char = self.Player.Character
	local movement = self.Ctx.Controllers.Movement
	local hrp = char and getRoot(char) or nil

	if char then self:_setDashAttrs(char, false, "", false, false, 0, 0) end

	if movement and MovementConfig.Dash.PreserveAcceleration then
		movement.CurrentSpeed = math.max(movement.CurrentSpeed, self.State.PreservedCurrentSpeed)
		if self.State.PreservedFlowActive and MovementConfig.Dash.PreserveFlow then
			movement.FlowActive = true
		end
	end

	if hrp and MovementConfig.Dash.RestoreMomentumOnEnd then
		local restoreFactor = if self.State.InAir
			then (MovementConfig.Dash.Air.RestoreMomentumFactor or MovementConfig.Dash.RestoreMomentumFactor or 0.85)
			else (MovementConfig.Dash.Ground.RestoreMomentumFactor or MovementConfig.Dash.RestoreMomentumFactor or 1.0)
		local restored = self.State.PreservedVelocity * restoreFactor
		if self.State.InAir then
			hrp.AssemblyLinearVelocity = restored
		else
			hrp.AssemblyLinearVelocity = Vector3.new(restored.X, hrp.AssemblyLinearVelocity.Y, restored.Z)
		end
	end

	self.State = {
		Active = false, EndsAt = 0, Direction = "Forward",
		InAir = false, Accelerated = false, Velocity = Vector3.zero,
		Duration = 0, PreservedVelocity = Vector3.zero,
		PreservedCurrentSpeed = 0, PreservedFlowActive = false,
	}
end

function DashController:_stepActive(hrp: BasePart)
	if now() >= self.State.EndsAt then self:_stopDash(); return end

	local alpha = if self.State.InAir
		then (MovementConfig.Dash.Air.MomentumBlendAlpha or 0.2)
		else (MovementConfig.Dash.Ground.MomentumBlendAlpha or 0.1)

	local current = hrp.AssemblyLinearVelocity
	local target = self.State.Velocity

	if self.State.InAir then
		hrp.AssemblyLinearVelocity = current:Lerp(target, math.clamp(alpha, 0, 1))
	else
		local blendedXZ = Vector3.new(current.X, 0, current.Z):Lerp(Vector3.new(target.X, 0, target.Z), math.clamp(alpha, 0, 1))
		hrp.AssemblyLinearVelocity = Vector3.new(blendedXZ.X, current.Y, blendedXZ.Z)
	end
end

function DashController:_tryStart(hum: Humanoid, hrp: BasePart)
	local input = self.Ctx.Input
	local requested = now() - (input.DashRequestedAt or 0) <= 0.15
	if not requested then return end

	local inAir = hum.FloorMaterial == Enum.Material.Air
	local direction = self:_getDashDirection(hum, hrp)
	if inAir then direction = "Forward" end

	local movement = self.Ctx.Controllers.Movement
	local accelerated = movement ~= nil and movement.FlowActive == true
	local preservedCurrentSpeed = movement and movement.CurrentSpeed or 0
	local preservedFlowActive = movement and movement.FlowActive == true or false
	local preservedVelocity = hrp.AssemblyLinearVelocity

	if not self:_canDash(hum, inAir) then return end

	local wallRun = self.Ctx.Controllers.WallRun
	if wallRun and wallRun.State and wallRun.State.Active and MovementConfig.Dash.StopWallRunOnDash then
		wallRun:_stop(self.Player.Character :: Model)
	end

	local velocity, duration = self:_buildVelocity(direction, inAir, hrp, preservedVelocity)
	self:_startDash(direction, inAir, accelerated, velocity, duration, preservedVelocity, preservedCurrentSpeed, preservedFlowActive)
end

function DashController:_step()
	local char = self.Player.Character
	if not char then return end
	local hum = getHumanoid(char)
	local hrp = getRoot(char)
	if not hum or not hrp then return end
	if hum.Health <= 0 then self:_stopDash(); return end
	if self.State.Active then self:_stepActive(hrp); return end
	self:_tryStart(hum, hrp)
end

function DashController:Start()
	if self.Conn then return end
	self.Conn = RunService.RenderStepped:Connect(function()
		self:_step()
	end)
end

function DashController:Destroy()
	if self.Conn then self.Conn:Disconnect(); self.Conn = nil end
	self:_stopDash()
end

return DashController
