--!strict
-- 仮のHUD：何夜目（満月）、昼/夜/朝、残り時間、ライブゲージ。
-- 2行目：持っている光／持てる数、みんなで納めた光、ライブの光（攻撃力ボーナス）、ふじゅ～、自己ベスト。
-- 状態は ReplicatedStorage の属性から読む（PhaseService が書く）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local PHASE_LABELS: { [string]: string } =
	{ day = "昼", night = "夜", morning = "朝", gameover = "ゲームオーバー" }

local HudController = {}

local label: TextLabel
local lightLabel: TextLabel

function HudController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	label = Instance.new("TextLabel")
	label.Name = "PhaseLabel"
	label.Size = UDim2.fromOffset(420, 48)
	label.Position = UDim2.new(0.5, -210, 0, 12)
	label.BackgroundTransparency = 0.3
	label.BackgroundColor3 = Color3.fromRGB(30, 22, 70)
	label.TextColor3 = Color3.fromRGB(255, 244, 207)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui

	lightLabel = label:Clone()
	lightLabel.Name = "LightLabel"
	lightLabel.Size = UDim2.fromOffset(420, 32)
	lightLabel.Position = UDim2.new(0.5, -210, 0, 64)
	lightLabel.TextColor3 = Color3.fromRGB(255, 211, 107)
	lightLabel.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function HudController:Start()
	RunService.RenderStepped:Connect(function()
		local phase = ReplicatedStorage:GetAttribute("Phase") or "day"
		local night = ReplicatedStorage:GetAttribute("Night") or 1
		local endsAt = ReplicatedStorage:GetAttribute("PhaseEndsAt") or 0
		local gauge = ReplicatedStorage:GetAttribute("LiveGauge") or 100
		local isBossNight = ReplicatedStorage:GetAttribute("IsBossNight") == true
		local remain = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
		label.Text = string.format(
			"%d夜目%s  %s 残り%d秒  ライブ %d/%d  サビ %d%%",
			night,
			if isBossNight then " 満月" else "",
			PHASE_LABELS[phase] or tostring(phase),
			remain,
			gauge,
			ReplicatedStorage:GetAttribute("LiveGaugeMax") or Config.LiveGauge.Max,
			math.floor(
				((ReplicatedStorage:GetAttribute("SabiGauge") or 0) :: number) / Config.LiveGauge.SabiMax * 100 + 0.5
			)
		)

		local player = Players.LocalPlayer
		local carried = player:GetAttribute("CarriedLight") or 0
		local carryLimit = player:GetAttribute("CarryLimit") or 5
		local stored = ReplicatedStorage:GetAttribute("StoredLight") or 0
		local buff = ReplicatedStorage:GetAttribute("LightBuff") or 0
		lightLabel.Text = string.format(
			"光 %d/%d  みんなで %d個  ライブの光 +%d%%  ふじゅ～ %d  ベスト %d夜",
			carried,
			carryLimit,
			stored,
			math.floor((buff :: number) * 100 + 0.5),
			player:GetAttribute("Fujyu") or 0,
			player:GetAttribute("BestNight") or 0
		)
	end)
end

return HudController
