--!strict

local MovementConfig = {}

MovementConfig.DisableDefaultAnimate = true
MovementConfig.MoveEpsilon = 0.05

MovementConfig.Input = {
	RunKey = Enum.KeyCode.LeftShift,
	DashKey = Enum.KeyCode.Q,
}

MovementConfig.Animation = {
	FadeTime = 0.15,
	ActionFadeTime = 0.1,
	LandGrace = 1,

	RunAnimSpeed = 1,
	MidairRunAnimSpeed = 0.3,

	BaseLandingAnimSpeed = -1,
	BaseLandingFadeTime = 0.06,
	BaseLandingAnimWeight = 0.08,
}

MovementConfig.Speed = {
	BaseWalkSpeed = 16,
	BaseRunSpeed = 24,
	AcceleratedRunSpeed = 41,
	MaxRunSpeed = 41,
}

MovementConfig.Acceleration = {
	Enabled = true,

	InitialRunSpeed = 18,
	GroundAccelRate = 14,
	GroundDecelRate = 16,
	IdleDecelRate = 20,
}

MovementConfig.Burst = {
	Enabled = true,
	BurstSpeed = 41,
	MinDuration = 0.2,
}

MovementConfig.Flow = {
	Enabled = true,
	FailSpeedDrop = 22,
	LoseOnStop = true,
	LoseOnHardCollision = true,
	LoseInAirIfNoChain = false,
}

MovementConfig.WallRun = {
	Enabled = true,

	MaxDuration = 10,
	WallCheckDistance = 2.35,
	MinMoveDot = 0.02,

	UpwardInfluence = 28,
	DownwardInfluence = 18,
	SideSpeed = 34,
	StickForce = 30,

	Cooldown = 0.08,
	MinAirTime = 0.04,

	LostWallGrace = 0.06,
	ExitAnimGrace = 0.16,
	LookDeadzone = 0.04,
	EntryUpwardBoost = 18,

	JumpOffUpwardBoost = 48,
	JumpOffSideBoost = 34,
	JumpOffForwardFactor = 0.55,
	JumpAnimDuration = 0.22,

	MomentumCarryFactor = 0.25,
	MomentumBlendAlpha = 0.2,
	JumpMomentumCarryFactor = 0.2,
}

MovementConfig.Dash = {
	Enabled = true,

	Ground = {
		ForwardSpeed = 72,
		BackSpeed = 60,
		SideSpeed = 64,
		Duration = 0.18,
		Cooldown = 0.7,
		MomentumCarryFactor = 0.35,
		RestoreMomentumFactor = 1.0,
		MomentumBlendAlpha = 0.1,
	},

	Air = {
		ForwardSpeed = 70,
		Duration = 0.16,
		Cooldown = 0.85,
		MomentumCarryFactor = 0.35,
		RestoreMomentumFactor = 0.9,
		MomentumBlendAlpha = 0.2,
	},

	PreserveMomentum = true,
	MomentumCarryFactor = 0.35,
	RestoreMomentumOnEnd = true,
	RestoreMomentumFactor = 1.0,
	PreserveFlow = true,
	PreserveAcceleration = true,

	StopWallRunOnDash = true,
	ActionLockDuration = 0.16,
	AnimDuration = 0.32,
}

print("[MovementConfig] Initialized")

return MovementConfig
