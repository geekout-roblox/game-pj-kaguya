--!strict
-- コントローラーのひな形。新しいコントローラーはこのファイルをコピーして作る。

local Players = game:GetService("Players")

local ExampleController = {}

function ExampleController:Init() end

function ExampleController:Start()
	local player = Players.LocalPlayer
	print(`[ExampleController] ようこそ {player.Name}`)
end

return ExampleController
