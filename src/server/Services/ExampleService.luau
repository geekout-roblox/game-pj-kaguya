--!strict
-- サービスのひな形。新しいサービスはこのファイルをコピーして作る。
-- ※ クライアントから届く値は信用せず、必ずサーバー側で検証すること。

local Players = game:GetService("Players")

local ExampleService = {}

function ExampleService:Init()
	-- 他のサービスに依存しない準備処理
end

function ExampleService:Start()
	Players.PlayerAdded:Connect(function(player: Player)
		print(`[ExampleService] {player.Name} が参加しました`)
	end)
end

return ExampleService
