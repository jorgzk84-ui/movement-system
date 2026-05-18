--!strict

local MovementStateMachine = {}
MovementStateMachine.__index = MovementStateMachine

export type Decision = {
	Ok: boolean,
	Reason: string?,
}

type AttributeMap = { [string]: any }

local function getChar(player: Player): Model?
	return player.Character
end

local function getAttrBool(char: Model, name: string): boolean
	return char:GetAttribute(name) == true
end

function MovementStateMachine.new()
	return setmetatable({}, MovementStateMachine)
end

function MovementStateMachine:GetSnapshot(player: Player): AttributeMap
	local char = getChar(player)
	if not char then return {} end
	return {
		Stunned = getAttrBool(char, "Stunned"),
	}
end

function MovementStateMachine:CanMotor(player: Player): Decision
	local char = getChar(player)
	if not char then return { Ok = false, Reason = "NoCharacter" } end
	if getAttrBool(char, "Stunned") then return { Ok = false, Reason = "Stunned" } end
	return { Ok = true, Reason = nil }
end

function MovementStateMachine:OnLanded(player: Player)
	local char = getChar(player)
	if not char then return end
end

return MovementStateMachine
