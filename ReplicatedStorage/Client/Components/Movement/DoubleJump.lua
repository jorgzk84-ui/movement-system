--!strict

local DoubleJump = {}
DoubleJump.__index = DoubleJump

function DoubleJump.new(ctx)
	return setmetatable({ Ctx = ctx }, DoubleJump)
end

function DoubleJump:Destroy() end
return DoubleJump
