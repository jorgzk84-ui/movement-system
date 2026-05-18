--!strict

local StateDefs = require(script.Parent.StateDefs)

local StateCodec = {}

StateCodec.Types = {
	[StateDefs.Keys.Dashing] = "bool",
	[StateDefs.Keys.DashDirection] = "string",
	[StateDefs.Keys.DashInAir] = "bool",
	[StateDefs.Keys.DashAccelerated] = "bool",
	[StateDefs.Keys.DashEndAt] = "number",
	[StateDefs.Keys.DashAnimEndAt] = "number",
}

function StateCodec.GetType(key: string): string?
	return StateCodec.Types[key]
end

function StateCodec.IsSupported(key: string): boolean
	return StateCodec.Types[key] ~= nil
end

function StateCodec.Encode(key: string, value: any): any
	local valueType = StateCodec.Types[key]
	if not valueType then return value end
	if valueType == "bool" then return value == true end
	if valueType == "string" then return if value == nil then "" else tostring(value) end
	if valueType == "number" then return tonumber(value) or 0 end
	return value
end

function StateCodec.Decode(key: string, value: any): any
	local valueType = StateCodec.Types[key]
	if not valueType then return value end
	if valueType == "bool" then return value == true end
	if valueType == "string" then return if value == nil then "" else tostring(value) end
	if valueType == "number" then return tonumber(value) or 0 end
	return value
end

return StateCodec
