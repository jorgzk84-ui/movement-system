--!strict

local RS = game:GetService("ReplicatedStorage")
local ByteNet = require(RS.Packages.ByteNet)

local Packets = ByteNet.defineNamespace("Game", function()
	return {
		WallRunStartRequest = ByteNet.definePacket({
			value = ByteNet.nothing,
		}),

		WallRunLookUpdate = ByteNet.definePacket({
			value = ByteNet.float32,
		}),

		WallRunSprintUpdate = ByteNet.definePacket({
			value = ByteNet.bool,
		}),

		DashRequest = ByteNet.definePacket({
			value = ByteNet.struct({
				kind = ByteNet.string,
				direction = ByteNet.string,
				inAir = ByteNet.bool,
				accelerated = ByteNet.bool,
			}),
		}),

		DashApproved = ByteNet.definePacket({
			value = ByteNet.struct({
				kind = ByteNet.string,
				direction = ByteNet.string,
				inAir = ByteNet.bool,
				accelerated = ByteNet.bool,
				duration = ByteNet.float32,
			}),
		}),

		DashDenied = ByteNet.definePacket({
			value = ByteNet.string,
		}),

		M1Request = ByteNet.definePacket({
			value = ByteNet.uint8,
		}),

		M1Approved = ByteNet.definePacket({
			value = ByteNet.uint8,
		}),

		M1Denied = ByteNet.definePacket({
			value = ByteNet.string,
		}),

		BlockStart = ByteNet.definePacket({
			value = ByteNet.nothing,
		}),

		BlockEnd = ByteNet.definePacket({
			value = ByteNet.nothing,
		}),

		BlockConfirmed = ByteNet.definePacket({
			value = ByteNet.bool,
		}),

		StateUpdate = ByteNet.definePacket({
			value = ByteNet.struct({
				userId = ByteNet.int32,
				key = ByteNet.string,
				val = ByteNet.unknown,
			}),
		}),

		DamageDealt = ByteNet.definePacket({
			value = ByteNet.struct({
				target = ByteNet.inst,
				amount = ByteNet.float32,
			}),
		}),

		InventorySync = ByteNet.definePacket({
			value = ByteNet.unknown,
		}),

		EquipItem = ByteNet.definePacket({
			value = ByteNet.string,
		}),

		EquipConfirmed = ByteNet.definePacket({
			value = ByteNet.string,
		}),
	}
end)

return Packets
