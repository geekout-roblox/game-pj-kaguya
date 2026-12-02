--!strict
-- サーバーからのお知らせを、画面の上のほうに少しのあいだ出す。
-- （PJ-ALPHA の NoticeController.luau を流用。UI 部品の共通モジュールはまだないので、ここで作る）

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)

local SHOW_SECONDS = 2.5

local NoticeController = {}

local holder: Frame

local function show(text: unknown)
	if typeof(text) ~= "string" then
		return
	end
	local label = Instance.new("TextLabel")
	label.Name = "Notice"
	label.Text = text
	label.Size = UDim2.new(1, 0, 0, 34)
	label.BackgroundColor3 = Color3.fromRGB(30, 22, 70)
	label.BackgroundTransparency = 0.2
	label.TextColor3 = Color3.fromRGB(255, 244, 207)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	label.Parent = holder
	task.delay(SHOW_SECONDS, function()
		local goal = { TextTransparency = 1, BackgroundTransparency = 1 }
		local fade = TweenService:Create(label, TweenInfo.new(0.4), goal)
		fade:Play()
		fade.Completed:Wait()
		label:Destroy()
	end)
end

function NoticeController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Notices"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(0.5, 0.2)
	holder.Size = UDim2.fromScale(0.5, 0.3)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = holder
end

function NoticeController:Start()
	Remotes.getEvent(Remotes.SHOW_NOTICE).OnClientEvent:Connect(show)
end

return NoticeController
