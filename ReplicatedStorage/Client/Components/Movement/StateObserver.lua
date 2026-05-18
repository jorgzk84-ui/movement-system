--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StateDefs = require(ReplicatedStorage.Shared.State.StateDefs)
local StateCodec = require(ReplicatedStorage.Shared.State.StateCodec)

local StateObserver = {}
StateObserver.__index = StateObserver

type CallbackMap = {
	[string]: { (Model, any) -> () },
}

function StateObserver.new()
	return setmetatable({
		Callbacks = {} :: CallbackMap,
		Conns = {} :: { [Model]: { RBXScriptConnection } },
	}, StateObserver)
end

function StateObserver:ObserveKey(key: string, callback: (Model, any) -> ())
	if not self.Callbacks[key] then
		self.Callbacks[key] = {}
	end
	table.insert(self.Callbacks[key], callback)
end

function StateObserver:_fire(char: Model, key: string, rawValue: any)
	local decoded = StateCodec.Decode(key, rawValue)
	local list = self.Callbacks[key]
	if not list then return end
	for _, cb in ipairs(list) do
		cb(char, decoded)
	end
end

function StateObserver:BindCharacter(char: Model)
	if self.Conns[char] then return end

	local conns = {} :: { RBXScriptConnection }
	self.Conns[char] = conns

	for _, key in pairs(StateDefs.Keys) do
		table.insert(conns, char:GetAttributeChangedSignal(key):Connect(function()
			self:_fire(char, key, char:GetAttribute(key))
		end))
		self:_fire(char, key, char:GetAttribute(key))
	end

	table.insert(conns, char.Destroying:Connect(function()
		self:UnbindCharacter(char)
	end))
end

function StateObserver:UnbindCharacter(char: Model)
	local conns = self.Conns[char]
	if not conns then return end
	for _, c in ipairs(conns) do
		pcall(function() c:Disconnect() end)
	end
	self.Conns[char] = nil
end

function StateObserver:Destroy()
	for char in pairs(self.Conns) do
		self:UnbindCharacter(char)
	end
end

return StateObserver
