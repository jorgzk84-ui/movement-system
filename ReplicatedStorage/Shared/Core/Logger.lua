--!strict

local Logger = {}
Logger.__index = Logger

function Logger.new(scope: string)
	return setmetatable({ Scope = scope }, Logger)
end

function Logger:Info(msg: string)
	print(("[%s] %s"):format(self.Scope, msg))
end

function Logger:Warn(msg: string)
	warn(("WARNING [%s] %s"):format(self.Scope, msg))
end

return Logger
