--!strict
-- （PJ-ALPHA の Notice.luau を流用）
-- プレイヤーの画面にお知らせ（短い文）を出す。表示はクライアントの NoticeController。

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Notice = {}

function Notice.send(player: Player, text: string)
	Remotes.getEvent(Remotes.SHOW_NOTICE):FireClient(player, text)
end

return Notice
