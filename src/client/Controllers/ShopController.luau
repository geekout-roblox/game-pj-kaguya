--!strict
-- ショップ画面（試作の指示書 v1「⑦経済とショップ」「⑨画面」／ docs/PR_PLAN.md ⑤）。
-- 画面右のショップボタンで開く／閉じる（マップに屋台を置いたときは、乗っても開く：サーバーから OpenShop）。タブは「武器／強化／ステージ強化／課金」。
-- 表示はプレイヤーの属性（Fujyu・WeaponLv_<武器>・Stage_<強化>）から作る。買うボタンはサーバーにお願いするだけで、
-- 値段・残高・持ち物の確認はサーバー（ProgressService）が行う。
-- 「課金」タブは Robux の購入画面を出すだけ。付与はサーバー（MonetizationService）が行う。
-- スマホで押しやすいよう、ボタンは大きめ・画面の大きさに合わせて伸び縮みする。

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

type Tab = "weapon" | "upgrade" | "stage" | "robux"
type Row = { title: string, detail: string, buttonText: string, isEnabled: boolean, onPress: (() -> ())? }

local TABS: { { key: Tab, label: string } } = {
	{ key = "weapon", label = "武器" },
	{ key = "upgrade", label = "強化" },
	{ key = "stage", label = "ステージ" },
	{ key = "robux", label = "課金" },
}
local COLOR_BG = Color3.fromRGB(30, 22, 70)
local COLOR_ROW = Color3.fromRGB(58, 47, 128)
local COLOR_TEXT = Color3.fromRGB(255, 244, 207)
local COLOR_BUY = Color3.fromRGB(255, 122, 200)
local COLOR_OFF = Color3.fromRGB(90, 84, 120)
local COLOR_TAB_ON = Color3.fromRGB(255, 211, 107)

local ShopController = {}

local player = Players.LocalPlayer
local requestPurchase: RemoteEvent
local gui: ScreenGui
local list: ScrollingFrame
local fujyuLabel: TextLabel
local tabButtons: { [Tab]: TextButton } = {}
local currentTab: Tab = "weapon"

local function getFujyu(): number
	return (player:GetAttribute("Fujyu") :: number?) or 0
end

local function getLevel(weaponKey: string): number
	return (player:GetAttribute(`WeaponLv_{weaponKey}`) :: number?) or 0
end

local function buy(kind: string, key: string): () -> ()
	return function()
		requestPurchase:FireServer(kind, key)
	end
end

local function buildRows(tab: Tab): { Row }
	local rows: { Row } = {}
	local fujyu = getFujyu()
	if tab == "weapon" then
		for _, weaponKey in Config.WeaponOrder do
			local price = Config.Weapons[weaponKey].price
			local isOwned = getLevel(weaponKey) > 0
			table.insert(rows, {
				title = Config.WeaponNames[weaponKey],
				detail = if isOwned
					then "持っている"
					elseif price == 0 then "初期装備"
					else `{price} ふじゅ～`,
				buttonText = if isOwned then "持っている" else "買う",
				isEnabled = not isOwned and fujyu >= price,
				onPress = buy("weapon", weaponKey),
			})
		end
	elseif tab == "upgrade" then
		for _, weaponKey in Config.WeaponOrder do
			local level = getLevel(weaponKey)
			if level > 0 then
				local isMax = level >= Config.MaxWeaponLevel
				local price = if isMax then 0 else Config.UpgradePrices[level]
				table.insert(rows, {
					title = `{Config.WeaponNames[weaponKey]}  Lv{level}`,
					detail = if isMax
						then "最大レベル"
						else `Lv{level + 1} へ：{price} ふじゅ～（攻撃力 +{math.floor(
							Config.UpgradeDamageStep * 100
						)}%）`,
					buttonText = if isMax then "最大" else "強化",
					isEnabled = not isMax and fujyu >= price,
					onPress = buy("upgrade", weaponKey),
				})
			end
		end
	elseif tab == "stage" then
		for _, upgradeKey in Config.StageUpgradeOrder do
			local upgrade = Config.StageUpgrades[upgradeKey]
			local isOwned = player:GetAttribute(`Stage_{upgradeKey}`) == true
			table.insert(rows, {
				title = upgrade.name,
				detail = if isOwned
					then "持っている（みんなに効く）"
					else `{upgrade.price} ふじゅ～（みんなに効く）`,
				buttonText = if isOwned then "持っている" else "買う",
				isEnabled = not isOwned and fujyu >= upgrade.price,
				onPress = buy("stage", upgradeKey),
			})
		end
	else
		for _, entry in Products.ShopOrder do
			if entry.kind == "pass" then
				local pass = Products.GamePasses[entry.key]
				local isOwned = player:GetAttribute(`Pass_{entry.key}`) == true
				table.insert(rows, {
					title = pass.name,
					detail = if isOwned then "持っている" else pass.detail,
					buttonText = if pass.id == 0
						then "準備中"
						elseif isOwned then "持っている"
						else `R$ {pass.robux}`,
					isEnabled = pass.id ~= 0 and not isOwned,
					onPress = function()
						MarketplaceService:PromptGamePassPurchase(player, pass.id)
					end,
				})
			else
				local product = Products.DevProducts[entry.key]
				table.insert(rows, {
					title = product.name,
					detail = product.detail,
					buttonText = if product.id == 0 then "準備中" else `R$ {product.robux}`,
					isEnabled = product.id ~= 0,
					onPress = function()
						MarketplaceService:PromptProductPurchase(player, product.id)
					end,
				})
			end
		end
	end
	return rows
end

local function makeRow(row: Row, order: number)
	local frame = Instance.new("Frame")
	frame.Name = `Row{order}`
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, -8, 0, 64)
	frame.BackgroundColor3 = COLOR_ROW
	Instance.new("UICorner").Parent = frame

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.68, -12, 0.55, 0)
	title.Position = UDim2.fromOffset(12, 4)
	title.BackgroundTransparency = 1
	title.TextColor3 = COLOR_TEXT
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.Text = row.title
	title.Parent = frame

	local detail = title:Clone()
	detail.Size = UDim2.new(0.68, -12, 0.35, 0)
	detail.Position = UDim2.new(0, 12, 0.58, 0)
	detail.Font = Enum.Font.Gotham
	detail.Text = row.detail
	detail.Parent = frame

	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0.3, -8, 1, -12)
	button.Position = UDim2.new(0.7, 0, 0, 6)
	button.BackgroundColor3 = if row.isEnabled then COLOR_BUY else COLOR_OFF
	button.TextColor3 = COLOR_TEXT
	button.TextScaled = true
	button.Font = Enum.Font.GothamBlack
	button.Text = row.buttonText
	button.AutoButtonColor = row.isEnabled
	Instance.new("UICorner").Parent = button
	button.Parent = frame
	if row.isEnabled and row.onPress then
		button.Activated:Connect(row.onPress)
	end

	frame.Parent = list
end

local function refresh()
	if not gui.Enabled then
		return
	end
	fujyuLabel.Text = `ふじゅ～ {getFujyu()}`
	for key, button in tabButtons do
		button.BackgroundColor3 = if key == currentTab then COLOR_TAB_ON else COLOR_ROW
		button.TextColor3 = if key == currentTab then COLOR_BG else COLOR_TEXT
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, row in buildRows(currentTab) do
		makeRow(row, index)
	end
end

local function open()
	gui.Enabled = true
	refresh()
end

local function close()
	gui.Enabled = false
end

local function toggle()
	if gui.Enabled then
		close()
	else
		open()
	end
end

-- 画面右のショップボタン（スマホで指が届く位置・大きさ）
local function buildOpenButton()
	local buttonGui = Instance.new("ScreenGui")
	buttonGui.Name = "ShopButton"
	buttonGui.ResetOnSpawn = false

	local button = Instance.new("TextButton")
	button.Name = "OpenShop"
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -16, 0.45, 0)
	button.Size = UDim2.fromOffset(84, 84)
	button.BackgroundColor3 = COLOR_BG
	button.BackgroundTransparency = 0.1
	button.TextColor3 = COLOR_TEXT
	button.TextScaled = true
	button.Font = Enum.Font.GothamBlack
	button.Text = "🏮\nショップ"
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR_BUY
	stroke.Thickness = 3
	stroke.Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 10)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = button
	button.Activated:Connect(toggle)
	button.Parent = buttonGui

	buttonGui.Parent = player:WaitForChild("PlayerGui")
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "Shop"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.55)
	panel.Size = UDim2.fromScale(0.9, 0.72)
	panel.BackgroundColor3 = COLOR_BG
	panel.BackgroundTransparency = 0.05
	Instance.new("UICorner").Parent = panel
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MaxSize = Vector2.new(640, 520)
	sizeLimit.Parent = panel
	panel.Parent = gui

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.5, 0, 0, 40)
	title.Position = UDim2.fromOffset(12, 6)
	title.BackgroundTransparency = 1
	title.TextColor3 = COLOR_TAB_ON
	title.TextScaled = true
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBlack
	title.Text = "屋台ショップ"
	title.Parent = panel

	fujyuLabel = title:Clone()
	fujyuLabel.Size = UDim2.new(0.35, 0, 0, 32)
	fujyuLabel.Position = UDim2.new(0.5, 0, 0, 10)
	fujyuLabel.TextColor3 = COLOR_TEXT
	fujyuLabel.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Size = UDim2.fromOffset(44, 44)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -6, 0, 6)
	closeButton.BackgroundColor3 = COLOR_ROW
	closeButton.TextColor3 = COLOR_TEXT
	closeButton.TextScaled = true
	closeButton.Font = Enum.Font.GothamBlack
	closeButton.Text = "×"
	Instance.new("UICorner").Parent = closeButton
	closeButton.Activated:Connect(close)
	closeButton.Parent = panel

	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -24, 0, 48)
	tabBar.Position = UDim2.fromOffset(12, 54)
	tabBar.BackgroundTransparency = 1
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Parent = tabBar
	tabBar.Parent = panel
	for index, tab in TABS do
		local button = Instance.new("TextButton")
		button.LayoutOrder = index
		button.Size = UDim2.new(0.25, -5, 1, 0)
		button.TextScaled = true
		button.Font = Enum.Font.GothamBold
		button.Text = tab.label
		Instance.new("UICorner").Parent = button
		button.Activated:Connect(function()
			currentTab = tab.key
			refresh()
		end)
		button.Parent = tabBar
		tabButtons[tab.key] = button
	end

	list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -24, 1, -118)
	list.Position = UDim2.fromOffset(12, 110)
	list.BackgroundTransparency = 1
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 6)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list
	list.Parent = panel

	gui.Parent = player:WaitForChild("PlayerGui")
end

function ShopController:Init()
	build()
	buildOpenButton()
end

function ShopController:Start()
	requestPurchase = Remotes.getEvent(Remotes.REQUEST_PURCHASE)
	Remotes.getEvent(Remotes.OPEN_SHOP).OnClientEvent:Connect(open)
	-- 残高や持ち物が変わったら表示を作り直す
	player.AttributeChanged:Connect(function(name: string)
		if
			name == "Fujyu"
			or string.find(name, "^WeaponLv_")
			or string.find(name, "^Stage_")
			or string.find(name, "^Pass_")
		then
			refresh()
		end
	end)
end

return ShopController
