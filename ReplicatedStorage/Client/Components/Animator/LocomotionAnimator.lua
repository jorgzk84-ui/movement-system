--!strict

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AnimationPlayer = require(ReplicatedStorage.Client.Components.Animator.AnimationPlayer)
local Animations = require(ReplicatedStorage.Client.Components.Animator.Animations)
local MovementConfig = require(ReplicatedStorage.Shared.Config.MovementConfig)

local LocomotionAnimator = {}
LocomotionAnimator.__index = LocomotionAnimator

local FADE = MovementConfig.Animation.FadeTime
local STOP_FADE = MovementConfig.Animation.ActionFadeTime

local function planarMagnitude(v: Vector3): number
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

local function chooseStopAnim(): number
	if math.random(1, 2) == 1 then
		return Animations.Stop.TripA
	end
	return Animations.Stop.TripB
end

local function makeRayParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	return params
end

local function getNearbyWallSide(character: Model, hrp: BasePart): "Left" | "Right"?
	local params = makeRayParams(character)
	local dist = (MovementConfig.WallRun.WallCheckDistance or 3.75) + 1.0

	local leftHit = Workspace:Raycast(hrp.Position, -hrp.CFrame.RightVector * dist, params)
	local rightHit = Workspace:Raycast(hrp.Position, hrp.CFrame.RightVector * dist, params)

	if leftHit and rightHit then
		if leftHit.Distance <= rightHit.Distance then
			return "Left"
		else
			return "Right"
		end
	end

	if leftHit then return "Left" end
	if rightHit then return "Right" end
	return nil
end

local function getNumberAttribute(inst: Instance, name: string, default: number): number
	local value = inst:GetAttribute(name)
	if typeof(value) == "number" then return value end
	return default
end

local function getBoolAttribute(inst: Instance, name: string): boolean
	return inst:GetAttribute(name) == true
end

function LocomotionAnimator.new(player: Player)
	return setmetatable({
		Player = player,
		AnimPlayer = nil :: any,
		Current = nil :: string?,
		LastState = "Idle",
		LastPlanarSpeed = 0,
		StopLockedUntil = 0,
		LastStopAnimId = nil :: number?,
		LastWallSide = "Left" :: "Left" | "Right",
		LastWallLikeUntil = 0,
		WallEntryLockedUntil = 0,
		LastWallActive = false,
		WallRunLockedUntil = 0,
		LastAirborneAt = 0,
		DashLockedUntil = 0,
	}, LocomotionAnimator)
end

function LocomotionAnimator:_getCharacterState()
	local char = self.Player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or not hrp:IsA("BasePart") then return char, nil, nil end
	return char, hum, hrp
end

function LocomotionAnimator:_ensurePlayer(humanoid: Humanoid)
	if self.AnimPlayer and self.AnimPlayer.Humanoid == humanoid then
		return self.AnimPlayer
	end
	if self.AnimPlayer then self.AnimPlayer:Destroy() end
	self.AnimPlayer = AnimationPlayer.new(humanoid)
	self.AnimPlayer:Preload(Animations.BasicList, Enum.AnimationPriority.Movement)
	return self.AnimPlayer
end

function LocomotionAnimator:_playState(name: string, id: number, speed: number?, priority: Enum.AnimationPriority?)
	if self.Current == name and self.AnimPlayer and self.AnimPlayer:IsPlaying(id) then
		if speed then
			local track = self.AnimPlayer:GetTrack(id)
			pcall(function() track:AdjustSpeed(speed) end)
		end
		return
	end
	self.Current = name
	self.AnimPlayer:StopAll(FADE)
	self.AnimPlayer:Play(id, FADE, priority or Enum.AnimationPriority.Movement, 1, speed or 1)
end

function LocomotionAnimator:_playStop(id: number)
	if self.Current == "Stop" and self.LastStopAnimId == id and self.AnimPlayer and self.AnimPlayer:IsPlaying(id) then
		return
	end
	self.Current = "Stop"
	self.LastStopAnimId = id
	self.AnimPlayer:StopAll(STOP_FADE)
	self.AnimPlayer:Play(id, STOP_FADE, Enum.AnimationPriority.Movement, 1, 1)
end

function LocomotionAnimator:_playWallEntry(side: "Left" | "Right")
	local fromRun = self.LastState == "Run" or self.LastState == "AccelerationRun"
	local animId: number
	if side == "Left" then
		animId = if fromRun then Animations.WallRun.JumpLeftFromRun else Animations.WallRun.JumpLeft
	else
		animId = if fromRun then Animations.WallRun.JumpRightFromRun else Animations.WallRun.JumpRight
	end
	self:_playState("WallEntry_" .. side, animId, 1, Enum.AnimationPriority.Action)
	self.LastState = "WallEntry_" .. side
	self.WallEntryLockedUntil = os.clock() + 0.22
	self.WallRunLockedUntil = os.clock() + 0.12
end

function LocomotionAnimator:_playWallRun(side: "Left" | "Right", playbackSpeed: number)
	if side == "Left" then
		self:_playState("WallRunLeft", Animations.WallRun.Left, playbackSpeed, Enum.AnimationPriority.Action)
		self.LastState = "WallRunLeft"
	else
		self:_playState("WallRunRight", Animations.WallRun.Right, playbackSpeed, Enum.AnimationPriority.Action)
		self.LastState = "WallRunRight"
	end
end

function LocomotionAnimator:_playWallJump(side: "Left" | "Right", fromRun: boolean)
	local animId: number
	if side == "Left" then
		animId = fromRun and Animations.WallRun.JumpLeftFromRun or Animations.WallRun.JumpLeft
		self:_playState("WallJumpLeft", animId, 1, Enum.AnimationPriority.Action)
		self.LastState = "WallJumpLeft"
	else
		animId = fromRun and Animations.WallRun.JumpRightFromRun or Animations.WallRun.JumpRight
		self:_playState("WallJumpRight", animId, 1, Enum.AnimationPriority.Action)
		self.LastState = "WallJumpRight"
	end
end

function LocomotionAnimator:_playDash(direction: string, inAir: boolean, accelerated: boolean)
	local animId: number
	local stateName: string
	if inAir then
		animId = Animations.Dash.AirForward
		stateName = "AirDash"
	else
		if direction == "Back" then
			animId = accelerated and Animations.Dash.SprintBack or Animations.Dash.Back
			stateName = accelerated and "SprintBackDash" or "BackDash"
		elseif direction == "Left" then
			animId = accelerated and Animations.Dash.SprintLeft or Animations.Dash.Left
			stateName = accelerated and "SprintLeftDash" or "LeftDash"
		elseif direction == "Right" then
			animId = accelerated and Animations.Dash.SprintRight or Animations.Dash.Right
			stateName = accelerated and "SprintRightDash" or "RightDash"
		else
			animId = Animations.Dash.Forward
			stateName = "ForwardDash"
		end
	end
	self:_playState(stateName, animId, 1, Enum.AnimationPriority.Action)
	self.LastState = stateName
end

function LocomotionAnimator:_getWalkAnimFromMove(hrp: BasePart, moveDir: Vector3): (string, number)
	local localDir = hrp.CFrame:VectorToObjectSpace(moveDir)
	local x = localDir.X
	local z = localDir.Z
	local forwardAmount = -z
	local backwardAmount = z
	local absX = math.abs(x)

	if forwardAmount > 0.55 and x < -0.3 then return "WalkForwardLeft", Animations.Walk.ForwardLeft end
	if forwardAmount > 0.55 and x > 0.3 then return "WalkForwardRight", Animations.Walk.ForwardRight end
	if backwardAmount > 0.45 then return "WalkBackward", Animations.Walk.Backward end
	if absX > 0.45 then
		if x < 0 then return "WalkLeft", Animations.Walk.Left
		else return "WalkRight", Animations.Walk.Right end
	end
	return "WalkForward", Animations.Walk.Forward
end

function LocomotionAnimator:_getWallPlaybackSpeed(char: Model): number
	local wallSpeed = getNumberAttribute(char, "WallRunSpeed", 0)
	local sprinting = getBoolAttribute(char, "WallRunSprinting")
	if sprinting then return math.clamp(wallSpeed / 28, 0.95, 1.45) end
	return math.clamp(wallSpeed / 18, 0.45, 0.9)
end

function LocomotionAnimator:Update()
	local char, hum, hrp = self:_getCharacterState()
	if not char or not hum or not hrp then return end

	self:_ensurePlayer(hum)

	local now = os.clock()
	local state = hum:GetState()
	local moveDir = hum.MoveDirection
	local moveMag = moveDir.Magnitude
	local planarSpeed = planarMagnitude(hrp.AssemblyLinearVelocity)

	local dashing = getBoolAttribute(char, "Dashing")
	local dashDirection = char:GetAttribute("DashDirection")
	local dashInAir = getBoolAttribute(char, "DashInAir")
	local dashAccelerated = getBoolAttribute(char, "DashAccelerated")
	local dashEndAt = getNumberAttribute(char, "DashEndAt", 0)
	local dashAnimEndAt = getNumberAttribute(char, "DashAnimEndAt", 0)

	if dashing and now < dashEndAt then
		local direction = "Forward"
		if dashDirection == "Back" or dashDirection == "Left" or dashDirection == "Right" or dashDirection == "Forward" then
			direction = dashDirection
		end
		self.StopLockedUntil = 0
		self.DashLockedUntil = math.max(dashEndAt, dashAnimEndAt)
		self:_playDash(direction, dashInAir, dashAccelerated)
		self.LastPlanarSpeed = planarSpeed
		self.LastWallActive = false
		return
	end

	if now < dashAnimEndAt then
		self.DashLockedUntil = dashAnimEndAt
		self.LastPlanarSpeed = planarSpeed
		return
	end

	local wallJumping = getBoolAttribute(char, "WallRunJumping")
	local wallJumpUntil = getNumberAttribute(char, "WallRunJumpAnimUntil", 0)
	local wallJumpSideAttr = char:GetAttribute("WallRunJumpSide")
	local wallJumpFromRun = getBoolAttribute(char, "WallRunJumpFromRun")

	if wallJumping and now < wallJumpUntil then
		local jumpSide: "Left" | "Right" = "Left"
		if wallJumpSideAttr == "Right" then jumpSide = "Right" end
		self.StopLockedUntil = 0
		self:_playWallJump(jumpSide, wallJumpFromRun)
		self.LastPlanarSpeed = planarSpeed
		self.LastWallActive = false
		return
	end

	local wallActive = getBoolAttribute(char, "WallRunActive")
	local wallSide = char:GetAttribute("WallRunSide")
	if wallSide == "Left" or wallSide == "Right" then self.LastWallSide = wallSide end

	local exitGraceUntil = getNumberAttribute(char, "WallRunExitGraceUntil", 0)
	local pendingEntryUntil = getNumberAttribute(self.Player, "PendingWallRunEntryUntil", 0)
	local jumpSuppressUntil = getNumberAttribute(self.Player, "JumpSuppressUntil", 0)

	local nearbyWallSide = getNearbyWallSide(char, hrp)
	if nearbyWallSide then
		self.LastWallSide = nearbyWallSide
		self.LastWallLikeUntil = now + 0.28
	end

	local airborne = state == Enum.HumanoidStateType.Freefall
		or state == Enum.HumanoidStateType.Jumping
		or state == Enum.HumanoidStateType.FallingDown

	if airborne then self.LastAirborneAt = now end

	local strongWallContext = wallActive
		or (airborne and nearbyWallSide ~= nil)
		or (airborne and now < self.LastWallLikeUntil)
		or (airborne and now < pendingEntryUntil)
		or (airborne and now < exitGraceUntil)
		or (now < self.WallRunLockedUntil)

	if strongWallContext then
		self.StopLockedUntil = 0
		local shouldEnter =
			(wallActive and not self.LastWallActive)
			or (airborne and now < pendingEntryUntil and now >= self.WallEntryLockedUntil
				and self.Current ~= "WallEntry_Left" and self.Current ~= "WallEntry_Right"
				and self.Current ~= "WallRunLeft" and self.Current ~= "WallRunRight")

		if shouldEnter then
			self:_playWallEntry(self.LastWallSide)
			self.LastPlanarSpeed = planarSpeed
			self.LastWallActive = wallActive
			return
		end

		if now < self.WallEntryLockedUntil then
			self.LastPlanarSpeed = planarSpeed
			self.LastWallActive = wallActive
			return
		end

		local wallPlayback = self:_getWallPlaybackSpeed(char)
		self:_playWallRun(self.LastWallSide, wallPlayback)
		self.LastPlanarSpeed = planarSpeed
		self.LastWallActive = wallActive
		return
	end

	self.LastWallActive = false
	self.WallEntryLockedUntil = 0

	if airborne then
		if now < jumpSuppressUntil or now < self.DashLockedUntil then
			self.LastPlanarSpeed = planarSpeed
			return
		end
		if self.Current == "WallEntry_Left" or self.Current == "WallEntry_Right"
			or self.Current == "WallRunLeft" or self.Current == "WallRunRight" then
			self.LastPlanarSpeed = planarSpeed
			return
		end
		self.StopLockedUntil = 0
		self:_playState("Jump", Animations.Basic.Jump, 1)
		self.LastState = "Jump"
		self.LastPlanarSpeed = planarSpeed
		return
	end

	if now < self.StopLockedUntil or now < self.DashLockedUntil then
		self.LastPlanarSpeed = planarSpeed
		return
	end

	if moveMag <= MovementConfig.MoveEpsilon or planarSpeed <= 0.5 then
		if (self.LastState == "Run" or self.LastState == "AccelerationRun") and self.LastPlanarSpeed >= MovementConfig.Speed.BaseRunSpeed - 0.5 then
			local stopId = chooseStopAnim()
			self.StopLockedUntil = now + 0.42
			self:_playStop(stopId)
			self.LastState = "Stop"
			self.LastPlanarSpeed = planarSpeed
			return
		end
		self:_playState("Idle", Animations.Basic.Idle, 1)
		self.LastState = "Idle"
		self.LastPlanarSpeed = planarSpeed
		return
	end

	if planarSpeed >= MovementConfig.Speed.AcceleratedRunSpeed - 1 then
		local accelScale = math.clamp(planarSpeed / math.max(MovementConfig.Speed.AcceleratedRunSpeed, 1), 0.95, 1.2)
		self.StopLockedUntil = 0
		self:_playState("AccelerationRun", Animations.Run.Acceleration, accelScale)
		self.LastState = "AccelerationRun"
		self.LastPlanarSpeed = planarSpeed
		return
	end

	if planarSpeed >= MovementConfig.Speed.BaseRunSpeed - 1 then
		local runScale = math.clamp(planarSpeed / math.max(MovementConfig.Speed.BaseRunSpeed, 1), 0.95, 1.15)
		self.StopLockedUntil = 0
		self:_playState("Run", Animations.Run.Normal, runScale)
		self.LastState = "Run"
		self.LastPlanarSpeed = planarSpeed
		return
	end

	local walkName, walkId = self:_getWalkAnimFromMove(hrp, moveDir)
	local walkScale = math.clamp(planarSpeed / math.max(MovementConfig.Speed.BaseWalkSpeed, 1), 0.85, 1.15)
	self.StopLockedUntil = 0
	self:_playState(walkName, walkId, walkScale)
	self.LastState = walkName
	self.LastPlanarSpeed = planarSpeed
end

function LocomotionAnimator:Destroy()
	if self.AnimPlayer then
		self.AnimPlayer:Destroy()
		self.AnimPlayer = nil
	end
end

return LocomotionAnimator
