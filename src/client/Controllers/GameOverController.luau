--!strict
-- ゲームオーバー画面（GDD「5. UI画面一覧」）：到達した夜、自己ベスト、「復活」ボタン（課金）、「もう一度」ボタン。
-- サーバーの RunFailed(到達した夜, 復活を待っているか) で開く。
--   待っているとき：のこり秒数と「復活」ボタンを出す。誰かが復活を買えば夜に戻り、画面は閉じる
--   待っていないとき：1夜目に戻ったことを少し出して閉じる
-- 「もう一度」は画面を閉じるだけ（復活がなければサーバーが1夜目から始める）。

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local COLOR_BG = Color3.fromRGB(30, 22, 70)
local COLOR_TEXT = Color3.fromRGB(255, 244, 207)
local COLOR_REVIVE = Color3.fromRGB(255, 122, 200)
local COLOR_RETRY = Color3.fromRGB(58, 47, 128)
local FINAL_SHOW_SECONDS = 4

local GameOverController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local titleLabel: TextLabel
local detailLabel: TextLabel
local reviveButton: TextButton
local shownAt = 0

local function makeButton(parent: Instance, text: string, color: Color3, position: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.44, 0, 0, 64)
	button.Position = position
	button.BackgroundColor3 = color
	button.TextColor3 = COLOR_TEXT
	button.TextScaled = true
	button.Font = Enum.Font.GothamBlack
	button.Text = text
	Instance.new("UICorner").Parent = button
	button.Parent = parent
	return button
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "GameOver"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 5

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.85, 0.5)
	panel.BackgroundColor3 = COLOR_BG
	panel.BackgroundTransparency = 0.05
	Instance.new("UICorner").Parent = panel
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(560, 320)
	sizeLimit.Parent = panel
	panel.Parent = gui

	titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -24, 0.28, 0)
	titleLabel.Position = UDim2.fromOffset(12, 8)
	titleLabel.BackgroundTransparency = 1
	titleLabel.TextColor3 = Color3.fromRGB(255, 211, 107)
	titleLabel.TextScaled = true
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Parent = panel

	detailLabel = titleLabel:Clone()
	detailLabel.Size = UDim2.new(1, -24, 0.3, 0)
	detailLabel.Position = UDim2.new(0, 12, 0.3, 0)
	detailLabel.TextColor3 = COLOR_TEXT
	detailLabel.Font = Enum.Font.GothamBold
	detailLabel.Parent = panel

	local revive = Products.DevProducts.REVIVE
	reviveButton = makeButton(panel, `復活 R$ {revive.robux}`, COLOR_REVIVE, UDim2.new(0.04, 0, 1, -78))
	reviveButton.Activated:Connect(function()
		if revive.id ~= 0 then
			MarketplaceService:PromptProductPurchase(player, revive.id)
		end
	end)
	local retryButton = makeButton(panel, "もう一度", COLOR_RETRY, UDim2.new(0.52, 0, 1, -78))
	retryButton.Activated:Connect(function()
		gui.Enabled = false
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function show(night: unknown, isWaiting: unknown)
	if typeof(night) ~= "number" then
		return
	end
	local best = (player:GetAttribute("BestNight") :: number?) or 0
	titleLabel.Text = "ライブが止まってしまった…"
	detailLabel.Text = `{night}夜目まで  ／  自己ベスト {best}夜`
	reviveButton.Visible = isWaiting == true and Products.DevProducts.REVIVE.id ~= 0
	gui.Enabled = true
	shownAt = os.clock()
	if isWaiting ~= true then
		local thisShow = shownAt
		task.delay(FINAL_SHOW_SECONDS, function()
			if shownAt == thisShow then
				gui.Enabled = false
			end
		end)
	end
end

function GameOverController:Init()
	build()
end

function GameOverController:Start()
	Remotes.getEvent(Remotes.RUN_FAILED).OnClientEvent:Connect(show)
	-- 復活して夜に戻ったら閉じる。待っているあいだは残り秒数を出す
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(function()
		if ReplicatedStorage:GetAttribute("Phase") == "night" then
			gui.Enabled = false
		end
	end)
	while true do
		if gui.Enabled and reviveButton.Visible and ReplicatedStorage:GetAttribute("Phase") == "gameover" then
			local endsAt = (ReplicatedStorage:GetAttribute("PhaseEndsAt") :: number?) or 0
			local remain = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
			titleLabel.Text = `ライブが止まってしまった…（復活できるのはあと{remain}秒）`
		end
		task.wait(0.25)
	end
end

return GameOverController
