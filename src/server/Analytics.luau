--!strict
-- （PJ-ALPHA の Analytics.luau を流用）
-- 分析イベントの送信（CONTRIBUTING.md「データ保存・課金・分析イベント送信は、他タイトルでも使える形でモジュール化する」）。
-- Roblox の AnalyticsService のカスタムイベントで送る。タイトルの中身には依存しない。
-- 送れなくてもゲームは止めない（失敗は Config.Debug.LogAnalyticsErrors のときだけ表示する）。

local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

-- カスタム項目は3つまで（AnalyticsService の決まり）
local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

local Analytics = {}

-- eventName：snake_case の「対象_動作」。value：数で見たい値（なければ nil）。fields：分類に使う文字（3つまで）
function Analytics.log(player: Player, eventName: string, value: number?, fields: { string }?)
	local customFields: { [string]: string } = {}
	for i, field in fields or {} do
		local key = FIELD_KEYS[i]
		if key then
			customFields[key] = field
		end
	end
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, customFields)
	end)
	if not ok and Config.Debug.LogAnalyticsErrors then
		warn(`[Analytics] {eventName} を送れませんでした: {err}`)
	end
end

return Analytics
