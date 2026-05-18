--!strict

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _b = Instance.new("BindableEvent") }, Signal)
end

function Signal:Connect(fn)
	return self._b.Event:Connect(fn)
end

function Signal:Fire(...)
	self._b:Fire(...)
end

function Signal:Destroy()
	self._b:Destroy()
end

return Signal
