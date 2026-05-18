--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local WallRunController = {}
WallRunController.__index = WallRunController

type WallState = {
	Active: boolean,
	Side: "Left" | "Right"?,
	Normal: Vector3,
	Direction: Vector3,
	StartedAt: number,
	LastEndAt: number,
	LostWallSince: number,
	Sprinting: boolean,
	PreservedVelocity: Vector3,
}

local function flatten(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function safeUnit(v: Vector3): Vector3
	local m = v.Magnitude
	if m <= 1e-5 then return Vector3.zero end
	return v / m
end

local function now(): number
	return os.clock()
end

local function getCfg()
	return MovementConfig.WallRun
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

local function makeParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	return params
end

local function shapeLookY(rawY: number): number
	local cfg = getCfg()
	local deadzone = cfg.LookDeadzone or 0.04
	local y = math.clamp(rawY, -1, 1)
	if math.abs(y) <= deadzone then return 0 end
	local sign = if y >= 0 then 1 else -1
	local normalized = (math.abs(y) - deadzone) / math.max(1 - deadzone, 1e-5)
	return sign * normalized
end

function WallRunController.new(ctx)
	return setmetatable({
		Ctx = ctx,
		Player = Players.LocalPlayer,
		Conn = nil :: RBXScriptConnection?,
		State = {
			Active = false,
			Side = nil,
			Normal = Vector3.zero,
			Direction = Vector3.zero,
			StartedAt = 0,
			LastEndAt = 0,
			LostWallSince = 0,
			Sprinting = false,
			PreservedVelocity = Vector3.zero,
		} :: WallState,
	}, WallRunController)
end

function WallRunController:_castSide(hrp: BasePart, character: Model, dir: Vector3): RaycastResult?
	local params = makeParams(character)
	return Workspace:Raycast(hrp.Position, dir * (getCfg().WallCheckDistance or 2.35), params)
end

function WallRunController:_getWallInfo(character: Model, hrp: BasePart): ("Left" | "Right"?, Vector3, Vector3)
	local leftHit = self:_castSide(hrp, character, -hrp.CFrame.RightVector)
	local rightHit = self:_castSide(hrp, character, hrp.CFrame.RightVector)

	local chosen: RaycastResult?
	local side: "Left" | "Right"?

	if leftHit and rightHit then
		if leftHit.Distance <= rightHit.Distance then chosen = leftHit; side = "Left"
		else chosen = rightHit; side = "Right" end
	elseif leftHit then chosen = leftHit; side = "Left"
	elseif rightHit then chosen = rightHit; side = "Right" end

	if not chosen or not side then return nil, Vector3.zero, Vector3.zero end

	local normal = chosen.Normal
	local tangent = flatten(normal:Cross(Vector3.yAxis))
	if tangent.Magnitude <= 1e-5 then return nil, Vector3.zero, Vector3.zero end

	local forward = flatten(hrp.CFrame.LookVector)
	if forward.Magnitude <= 1e-5 then forward = flatten(hrp.AssemblyLinearVelocity) end
	forward = safeUnit(forward)
	tangent = safeUnit(tangent)
	if tangent:Dot(forward) < 0 then tangent = -tangent end

	return side, normal, tangent
end

function WallRunController:_clearJumpAttrs(character: Model)
	character:SetAttribute("WallRunJumping", false)
	character:SetAttribute("WallRunJumpSide", "")
	character:SetAttribute("WallRunJumpFromRun", false)
	character:SetAttribute("WallRunJumpAnimUntil", 0)
end

function WallRunController:_setAttrs(character: Model)
	character:SetAttribute("WallRunActive", self.State.Active)
	character:SetAttribute("WallRunSide", self.State.Side or "")
	character:SetAttribute("WallRunSprinting", self.State.Sprinting)
end

function WallRunController:_canStart(character: Model, hum: Humanoid, hrp: BasePart): boolean
	local cfg = getCfg()
	if not cfg.Enabled then return false end
	if hum.FloorMaterial ~= Enum.Material.Air then return false end
	if now() - self.State.LastEndAt < (cfg.Cooldown or 0.08) then return false end

	local side, _, tangent = self:_getWallInfo(character, hrp)
	if not side then return false end

	local moveDir = flatten(hum.MoveDirection)
	if moveDir.Magnitude > 1e-5 then
		moveDir = safeUnit(moveDir)
		if moveDir:Dot(tangent) < (cfg.MinMoveDot or -0.15) then return false end
	end

	return true
end

function WallRunController:_start(character: Model, hrp: BasePart)
	local side, normal, direction = self:_getWallInfo(character, hrp)
	if not side then return end

	self.State.Active = true
	self.State.Side = side
	self.State.Normal = normal
	self.State.Direction = direction
	self.State.StartedAt = now()
	self.State.LostWallSince = 0
	self.State.Sprinting = self.Ctx.Input.RunHeld == true
	self.State.PreservedVelocity = hrp.AssemblyLinearVelocity

	self:_clearJumpAttrs(character)
	self:_setAttrs(character)

	local cfg = getCfg()
	local current = hrp.AssemblyLinearVelocity
	local sideSpeed = math.max(cfg.SideSpeed or 34, flatten(current).Magnitude)
	local intoWall = -normal * (cfg.StickForce or 30)
	local along = direction * sideSpeed
	local forwardBoost = safeUnit(hrp.CFrame.LookVector) * (cfg.EntryForwardBoost or 18)

	hrp.AssemblyLinearVelocity = Vector3.new(
		current.X + along.X + intoWall.X + forwardBoost.X,
		math.max(current.Y, cfg.EntryUpwardBoost or 18),
		current.Z + along.Z + intoWall.Z + forwardBoost.Z
	)
end

function WallRunController:_stop(character: Model)
	if self.State.Active then self.State.LastEndAt = now() end

	self.State.Active = false
	self.State.Side = nil
	self.State.Normal = Vector3.zero
	self.State.Direction = Vector3.zero
	self.State.StartedAt = 0
	self.State.LostWallSince = 0
	self.State.Sprinting = false
	self.State.PreservedVelocity = Vector3.zero

	character:SetAttribute("WallRunActive", false)
	character:SetAttribute("WallRunSide", "")
	character:SetAttribute("WallRunSprinting", false)
	character:SetAttribute("WallRunExitGraceUntil", now() + (getCfg().ExitAnimGrace or 0.1))
end

function WallRunController:_jumpOff(character: Model, hrp: BasePart)
	local cfg = getCfg()
	local side = self.State.Side
	if not side then self:_stop(character); return end

	local planarSpeed = flatten(hrp.AssemblyLinearVelocity).Magnitude
	local fromRun = self.State.Sprinting or planarSpeed >= (MovementConfig.Speed.BaseRunSpeed - 1)

	character:SetAttribute("WallRunJumping", true)
	character:SetAttribute("WallRunJumpSide", side)
	character:SetAttribute("WallRunJumpFromRun", fromRun)
	character:SetAttribute("WallRunJumpAnimUntil", now() + (cfg.JumpAnimDuration or 0.22))

	local current = hrp.AssemblyLinearVelocity
	local sidePush = self.State.Normal * (cfg.JumpOffSideBoost or 34)
	local upPush = Vector3.yAxis * (cfg.JumpOffUpwardBoost or 48)
	local forwardPush = self.State.Direction * math.max(cfg.SideSpeed or 34, planarSpeed)
	local carry = current * (cfg.JumpMomentumCarryFactor or 0.6)

	self:_stop(character)
	hrp.AssemblyLinearVelocity = carry + sidePush + upPush + forwardPush
end

function WallRunController:_step(_dt: number)
	local character = self.Player.Character
	if not character then return end

	local hum = getHumanoid(character)
	local hrp = getRoot(character)
	if not hum or not hrp then return end

	if character:GetAttribute("WallRunJumping") == true then
		local jumpAnimUntil = character:GetAttribute("WallRunJumpAnimUntil")
		if typeof(jumpAnimUntil) == "number" and now() >= jumpAnimUntil then
			self:_clearJumpAttrs(character)
		end
	end

	local inputState = self.Ctx.Input
	local camera = Workspace.CurrentCamera
	if not camera then return end

	local requestFresh = (now() - (inputState.WallRunRequestedAt or 0)) <= 0.22
	local jumpRequestFresh = (now() - (inputState.WallRunJumpRequestedAt or 0)) <= 0.18

	if not self.State.Active then
		if requestFresh and self:_canStart(character, hum, hrp) then
			self:_start(character, hrp)
		end
		return
	end

	if jumpRequestFresh then self:_jumpOff(character, hrp); return end
	if hum.FloorMaterial ~= Enum.Material.Air then self:_stop(character); return end
	if now() - self.State.StartedAt >= (getCfg().MaxDuration or 10) then self:_stop(character); return end

	local side, normal, direction = self:_getWallInfo(character, hrp)
	if not side then
		if self.State.LostWallSince <= 0 then self.State.LostWallSince = now() end
		local grace = getCfg().LostWallGrace or 0.03
		if now() - self.State.LostWallSince >= grace then self:_stop(character) end
		return
	end

	self.State.LostWallSince = 0
	self.State.Side = side
	self.State.Normal = normal
	self.State.Direction = direction
	self.State.Sprinting = inputState.RunHeld == true

	local cfg = getCfg()
	local shapedLook = shapeLookY(camera.CFrame.LookVector.Y)
	local current = hrp.AssemblyLinearVelocity
	local currentPlanar = flatten(current).Magnitude
	local targetWallSpeed = math.max(cfg.SideSpeed or 34, currentPlanar)
	local along = direction * targetWallSpeed
	local intoWall = -normal * (cfg.StickForce or 30)

	local targetY = current.Y
	if shapedLook > 0 then targetY = shapedLook * (cfg.UpwardInfluence or 28)
	elseif shapedLook < 0 then targetY = shapedLook * (cfg.DownwardInfluence or 18)
	else targetY = math.max(current.Y, 0) end

	local desiredXZ = Vector3.new(along.X + intoWall.X, 0, along.Z + intoWall.Z)
	local currentXZ = Vector3.new(current.X, 0, current.Z)
	local blendedXZ = currentXZ:Lerp(desiredXZ, math.clamp(cfg.MomentumBlendAlpha or 0.15, 0, 1))

	hrp.AssemblyLinearVelocity = Vector3.new(blendedXZ.X, targetY, blendedXZ.Z)

	self:_setAttrs(character)
	character:SetAttribute("WallRunSpeed", hrp.AssemblyLinearVelocity.Magnitude)
	character:SetAttribute("WallRunVerticalSpeed", targetY)
end

function WallRunController:Start()
	if self.Conn then return end
	self.Conn = RunService.RenderStepped:Connect(function(dt)
		self:_step(dt)
	end)
end

function WallRunController:Destroy()
	if self.Conn then self.Conn:Disconnect(); self.Conn = nil end
end

return WallRunController
