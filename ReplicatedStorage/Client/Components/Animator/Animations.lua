--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = ReplicatedStorage:WaitForChild("Assets")
local AnimFolder = Assets:WaitForChild("Animations")

local function idOf(name: string): number
	local anim = AnimFolder:WaitForChild(name)
	local animId = (anim :: Animation).AnimationId
	local id = tonumber(string.match(animId, "%d+"))
	assert(id ~= nil, ("Bad AnimationId for %s"):format(name))
	return id
end

local Animations = {}

Animations.Basic = {
	Idle = idOf("Idle"),
	Jump = idOf("Jump"),
}

Animations.Walk = {
	Forward = idOf("Walk"),
	Backward = idOf("BackWalk"),
	Left = idOf("WalkLeft"),
	Right = idOf("WalkRight"),
	ForwardLeft = idOf("ForwardWalkLeft"),
	ForwardRight = idOf("ForwardWalkRight"),
}

Animations.Run = {
	Normal = idOf("Run"),
	Acceleration = idOf("AccelerationRun"),
}

Animations.Stop = {
	TripA = idOf("TripA"),
	TripB = idOf("TripB"),
}

Animations.WallRun = {
	Left = idOf("WallRunning_Left"),
	Right = idOf("WallRunning_Right"),
	JumpLeft = idOf("WallJumpLeft"),
	JumpRight = idOf("WallJumpRight"),
	JumpLeftFromRun = idOf("WallJumpLeft_FromRun"),
	JumpRightFromRun = idOf("WallJumpRight_FromRun"),
}

Animations.Dash = {
	Forward = idOf("Forward Dash"),
	Back = idOf("Back Dash"),
	Left = idOf("Left Dash"),
	Right = idOf("Right Dash"),
	AirForward = idOf("AirDash"),

	SprintBack = idOf("Sprint_Back Dash"),
	SprintLeft = idOf("Sprint_Left Dash"),
	SprintRight = idOf("Sprint_Right Dash"),
}

Animations.BasicList = {
	Animations.Basic.Idle,
	Animations.Basic.Jump,

	Animations.Walk.Forward,
	Animations.Walk.Backward,
	Animations.Walk.Left,
	Animations.Walk.Right,
	Animations.Walk.ForwardLeft,
	Animations.Walk.ForwardRight,

	Animations.Run.Normal,
	Animations.Run.Acceleration,

	Animations.Stop.TripA,
	Animations.Stop.TripB,

	Animations.WallRun.Left,
	Animations.WallRun.Right,
	Animations.WallRun.JumpLeft,
	Animations.WallRun.JumpRight,
	Animations.WallRun.JumpLeftFromRun,
	Animations.WallRun.JumpRightFromRun,

	Animations.Dash.Forward,
	Animations.Dash.Back,
	Animations.Dash.Left,
	Animations.Dash.Right,
	Animations.Dash.AirForward,
	Animations.Dash.SprintBack,
	Animations.Dash.SprintLeft,
	Animations.Dash.SprintRight,
}

return Animations
