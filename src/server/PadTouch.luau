--!strict
-- （PJ-ALPHA の PadTouch.luau を流用）
-- 乗って使う円（買い物など）に、プレイヤーが乗ったときの処理をつなぐ。
-- 続けて何度も反応しないよう、プレイヤーごとに Config.PadCooldownSeconds 空ける。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PadTouch = {}

function PadTouch.connect(pad: BasePart, onStepped: (Player) -> ())
	local lastTime: { [Player]: number } = {}
	pad.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local player = if character then Players:GetPlayerFromCharacter(character) else nil
		if player == nil then
			return
		end
		local now = os.clock()
		if now - (lastTime[player] or 0) < Config.PadCooldownSeconds then
			return
		end
		lastTime[player] = now
		onStepped(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastTime[player] = nil
	end)
end

return PadTouch
