--!strict
-- 仮のHUD：何夜目（満月）、昼/夜/朝、残り時間、ライブゲージ。
-- 状態は ReplicatedStorage の属性から読む（PhaseService が書く）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PHASE_LABELS: { [string]: string } = { day = "昼", night = "夜", morning = "朝" }

local HudController = {}

local label: TextLabel

function HudController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false

	label = Instance.new("TextLabel")
	label.Name = "PhaseLabel"
	label.Size = UDim2.fromOffset(340, 48)
	label.Position = UDim2.new(0.5, -170, 0, 12)
	label.BackgroundTransparency = 0.3
	label.BackgroundColor3 = Color3.fromRGB(30, 22, 70)
	label.TextColor3 = Color3.fromRGB(255, 244, 207)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Parent = gui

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
			"%d夜目%s  %s 残り%d秒  ライブ %d",
			night,
			if isBossNight then " 満月" else "",
			PHASE_LABELS[phase] or tostring(phase),
			remain,
			gauge
		)
	end)
end

return HudController
