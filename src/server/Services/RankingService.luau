--!strict
-- ランキング板（試作の指示書 v1「⑨画面」のランキング板／ docs/PR_PLAN.md ⑤）。
-- マップの隅の板（Workspace.Map.RankingBoard）に、最高到達夜を2列で出す：
--   左：このサーバーにいる人（プレイヤーの属性 BestNight）
--   右：全体の上位（OrderedDataStore。Config.Ranking.RefreshSeconds ごとに読み直す）
-- 自己ベストが更新されたら ProgressService が RankingService.submit() を呼ぶ。書き込みはまとめて間隔を空けて行う。

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local RankingService = {}

local orderedStore: OrderedDataStore? = nil
local pending: { [number]: number } = {} -- UserId → 最高到達夜（まだ書いていない分）
local globalLines: { string } = {}
local serverLabel: TextLabel? = nil
local globalLabel: TextLabel? = nil

function RankingService.submit(player: Player, bestNight: number)
	if bestNight > 0 then
		pending[player.UserId] = bestNight
	end
end

local function flush()
	if orderedStore == nil then
		return
	end
	for userId, bestNight in table.clone(pending) do
		local ok, err = pcall(function()
			(orderedStore :: OrderedDataStore):UpdateAsync(tostring(userId), function(old: number?)
				return math.max(old or 0, bestNight)
			end)
		end)
		if ok then
			if pending[userId] == bestNight then
				pending[userId] = nil
			end
		else
			warn(`[RankingService] 全体ランキングに書けませんでした: {err}`)
		end
	end
end

local function getName(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	return if ok then name else "？？？"
end

local function readGlobal()
	if orderedStore == nil then
		globalLines = { "（全体ランキングは公開サーバーで表示）" }
		return
	end
	local ok, pages = pcall(function()
		return (orderedStore :: OrderedDataStore):GetSortedAsync(false, Config.Ranking.TopCount)
	end)
	if not ok then
		warn(`[RankingService] 全体ランキングを読めませんでした: {pages}`)
		return
	end
	local lines = {}
	for rank, entry in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(entry.key)
		local name = if userId then getName(userId) else "？？？"
		table.insert(lines, `{rank}. {name}  {entry.value}夜`)
	end
	globalLines = if #lines > 0 then lines else { "まだ記録がありません" }
end

local function render()
	local entries = {}
	for _, player in Players:GetPlayers() do
		table.insert(entries, { name = player.DisplayName, night = (player:GetAttribute("BestNight") :: number?) or 0 })
	end
	table.sort(entries, function(a, b)
		return a.night > b.night
	end)
	local lines = {}
	for rank, entry in entries do
		table.insert(lines, `{rank}. {entry.name}  {entry.night}夜`)
	end
	if serverLabel then
		serverLabel.Text = "このサーバー\n" .. table.concat(lines, "\n")
	end
	if globalLabel then
		globalLabel.Text = "ぜんたい\n" .. table.concat(globalLines, "\n")
	end
end

local function makeLabel(parent: Instance, x: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.48, 0.8)
	label.Position = UDim2.fromScale(x, 0.18)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(255, 244, 207)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextSize = 32
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.Parent = parent
	return label
end

local function buildBoard(board: BasePart)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "RankingGui"
	gui.Face = Enum.NormalId.Back -- マップの中央を向く面（PlaceholderMapService で向きを合わせている）
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = board

	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.15)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.fromRGB(255, 211, 107)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBlack
	title.Text = "最高到達夜ランキング"
	title.Parent = gui

	serverLabel = makeLabel(gui, 0.02)
	globalLabel = makeLabel(gui, 0.5)
end

function RankingService:Init()
	local ok, storeOrError = pcall(function()
		return DataStoreService:GetOrderedDataStore(Config.Ranking.StoreName)
	end)
	if ok then
		orderedStore = storeOrError :: OrderedDataStore
	else
		warn(`[RankingService] 全体ランキングを開けません: {storeOrError}`)
	end
end

function RankingService:Start()
	local map = workspace:WaitForChild("Map")
	local board = map:WaitForChild("RankingBoard", 10)
	if board and board:IsA("BasePart") then
		buildBoard(board)
	else
		warn("[RankingService] Map.RankingBoard が見つかりません")
	end
	Players.PlayerRemoving:Connect(function()
		task.defer(render)
	end)
	game:BindToClose(flush)

	-- 板はこまめに、全体ランキングの読み書きは間隔を空けて
	local sinceRefresh = math.huge
	while true do
		if sinceRefresh >= Config.Ranking.RefreshSeconds then
			sinceRefresh = 0
			flush()
			readGlobal()
		end
		render()
		task.wait(2)
		sinceRefresh += 2
	end
end

return RankingService
