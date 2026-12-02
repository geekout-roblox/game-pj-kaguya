-- 仮のHUD：昼/夜/朝、何夜目、残り時間、ライブゲージ。PR①の確認用
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LABELS = { day = "昼", night = "夜", morning = "朝" }

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Size = UDim2.fromOffset(320, 48)
label.Position = UDim2.new(0.5, -160, 0, 12)
label.BackgroundTransparency = 0.3
label.BackgroundColor3 = Color3.fromRGB(30, 22, 70)
label.TextColor3 = Color3.fromRGB(255, 244, 207)
label.TextScaled = true
label.Font = Enum.Font.GothamBold
label.Parent = gui

RunService.RenderStepped:Connect(function()
	local phase = ReplicatedStorage:GetAttribute("Phase") or "day"
	local night = ReplicatedStorage:GetAttribute("Night") or 1
	local endsAt = ReplicatedStorage:GetAttribute("PhaseEndsAt") or 0
	local gauge = ReplicatedStorage:GetAttribute("LiveGauge") or 100
	local remain = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
	local boss = ReplicatedStorage:GetAttribute("IsBossNight") and " 満月" or ""
	label.Text = string.format("%d夜目%s  %s 残り%d秒  ライブ %d", night, boss, LABELS[phase] or phase, remain, gauge)
end)
