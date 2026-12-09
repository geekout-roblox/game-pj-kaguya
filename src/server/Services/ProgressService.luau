--!strict
-- 成長と経済（試作の指示書 v1「⑦経済とショップ」／ docs/PR_PLAN.md ⑤）。
-- - 夜を越えた朝に、ふじゅ～を配る（GDD「4. 経済設計」の表＋8夜目以降の計算式＋貢献ボーナス）
-- - ショップ（ステージ横の屋台 Workspace.Map.ShopStall）：武器を買う／武器を強化する（Lv1〜5）／ステージを強化する
-- - データ保存（PlayerData）：ふじゅ～・持っている武器と強化Lv・ステージ強化・自己ベスト（最高到達夜）
-- 状態はプレイヤーの属性で公開する（クライアントのHUD・ショップが読む）：
--   Fujyu、WeaponLv_<武器>（0 = 持っていない）、Stage_<強化>（持っているか）、BestNight、IsDataLoaded
-- 購入はすべてサーバーで値段・持ち物・残高を確かめてから行う。
-- （集める→運ぶ→強くなる、データ保存の流れは PJ-ALPHA の作りを参考にした）

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)
local PadTouch = require(script.Parent.Parent.PadTouch)
local PlayerData = require(script.Parent.Parent.PlayerData)
local Weapons = require(script.Parent.Parent.Weapons)
local CheerLightService = require(script.Parent.CheerLightService)
local PhaseService = require(script.Parent.PhaseService)
local RankingService = require(script.Parent.RankingService)

local ProgressService = {}

local store = PlayerData.new({
	name = Config.Save.StoreName,
	version = Config.Save.Version,
	autosaveSeconds = Config.Save.AutosaveSeconds,
	default = function()
		return {
			fujyu = 0,
			weapons = { neon_sword = 1 }, -- 武器 → 強化Lv（初期装備はネオンソード Lv1）
			stage = {}, -- ステージ強化 → true
			bestNight = 0, -- 越えた夜の最高記録
			receipts = {}, -- 処理済みの課金（ProcessReceipt の PurchaseId）
			reviveTickets = 0, -- 間に合わなかった「復活」の持ち越し
		}
	end,
})

local lastRequest: { [Player]: number } = {}
local joinedAt: { [Player]: number } = {}

-- 夜の報酬にかける倍率（PR⑥でゲームパス「ふじゅ～2倍」を差し込む）
local rewardMultiplier: (Player) -> number = function(_player: Player)
	return 1
end

function ProgressService.setRewardMultiplier(getMultiplier: (Player) -> number)
	rewardMultiplier = getMultiplier
end

-- 属性を保存データに合わせる
local function publish(player: Player, data: { [string]: any })
	player:SetAttribute("Fujyu", data.fujyu)
	player:SetAttribute("BestNight", data.bestNight)
	player:SetAttribute("ReviveTickets", data.reviveTickets)
	for _, weaponKey in Config.WeaponOrder do
		player:SetAttribute(`WeaponLv_{weaponKey}`, data.weapons[weaponKey] or 0)
	end
	for _, upgradeKey in Config.StageUpgradeOrder do
		player:SetAttribute(`Stage_{upgradeKey}`, data.stage[upgradeKey] == true)
	end
end

-- ステージ強化は、サーバーに1人でも持っている人がいれば全員に効く（重ねがけはしない）
local function applyStageUpgrades()
	local hasUpgrade: { [string]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local data = if player.Parent then store.get(player) else nil
		if data then
			for key, isOwned in data.stage do
				if isOwned then
					hasUpgrade[key] = true
				end
			end
		end
	end
	local gaugeBonus = if hasUpgrade.live_gauge_max then Config.StageUpgrades.live_gauge_max.bonus else 0
	PhaseService:setLiveGaugeMax(Config.LiveGauge.Max * (1 + gaugeBonus))
	CheerLightService.setBuffMaxBonus(
		if hasUpgrade.collector_capacity then Config.StageUpgrades.collector_capacity.bonus else 0
	)
end

function ProgressService.getFujyu(player: Player): number
	local data = store.get(player)
	return if data then data.fujyu else 0
end

-- ふじゅ～を増やす（PR⑥のふじゅ～パックからも使う）。読み込み前なら false
function ProgressService.addFujyu(player: Player, amount: number): boolean
	if amount ~= amount or amount <= 0 then
		return false
	end
	local isUpdated = store.update(player, function(data)
		data.fujyu += math.floor(amount)
	end)
	if isUpdated then
		player:SetAttribute("Fujyu", ProgressService.getFujyu(player))
	end
	return isUpdated
end

-- 課金の付与（MonetizationService の ProcessReceipt から使う）。"granted" / "pending"
function ProgressService.grantOnce(player: Player, receiptId: string, change: ({ [string]: any }) -> ()): string
	local result = store.grantOnce(player, receiptId, change)
	local data = store.get(player)
	if data then
		publish(player, data)
	end
	return result
end

-- 持ち物を使う・書き換える（復活券など）。読み込み前なら false
function ProgressService.useItem(player: Player, change: ({ [string]: any }) -> ()): boolean
	local isUpdated = store.update(player, change)
	local data = store.get(player)
	if data then
		publish(player, data)
	end
	return isUpdated
end

local function spend(player: Player, price: number, item: string, change: ({ [string]: any }) -> ()): boolean
	local data = store.get(player)
	if data == nil then
		Notice.send(player, "データを読み込み中…少し待ってね")
		return false
	end
	if data.fujyu < price then
		Notice.send(player, `ふじゅ～が足りない！（あと {price - data.fujyu}）`)
		return false
	end
	store.update(player, function(d)
		d.fujyu -= price
		change(d)
	end)
	publish(player, data)
	Analytics.log(player, "shop_purchase", price, { item })
	return true
end

-- その夜を越えたときのふじゅ～（1〜7夜は表、8夜目以降は前の夜 ×1.08）
function ProgressService.getNightReward(night: number): number
	local row = Config.NightTable[night]
	if row then
		return row.fujyu
	end
	local lastNight = #Config.NightTable
	local base = Config.NightTable[lastNight].fujyu
	return math.floor(base * Config.EndlessGrowth.FujyuMul ^ (night - lastNight) + 0.5)
end

local function buyWeapon(player: Player, weaponKey: string)
	local stats = Config.Weapons[weaponKey]
	if stats == nil or Weapons.getLevel(player, weaponKey) > 0 then
		return
	end
	if spend(player, stats.price, `weapon_{weaponKey}`, function(data)
		data.weapons[weaponKey] = 1
	end) then
		Weapons.giveNow(player, weaponKey)
		Notice.send(player, `{Config.WeaponNames[weaponKey]}を手に入れた！`)
	end
end

local function upgradeWeapon(player: Player, weaponKey: string)
	local level = Weapons.getLevel(player, weaponKey)
	if level <= 0 or level >= Config.MaxWeaponLevel then
		return
	end
	local price = Config.UpgradePrices[level]
	if
		spend(player, price, `upgrade_{weaponKey}_lv{level + 1}`, function(data)
			data.weapons[weaponKey] = level + 1
		end)
	then
		Notice.send(player, `{Config.WeaponNames[weaponKey]}が Lv{level + 1} になった！`)
	end
end

local function buyStageUpgrade(player: Player, upgradeKey: string)
	local upgrade = Config.StageUpgrades[upgradeKey]
	local data = store.get(player)
	if upgrade == nil or (data and data.stage[upgradeKey]) then
		return
	end
	if spend(player, upgrade.price, `stage_{upgradeKey}`, function(d)
		d.stage[upgradeKey] = true
	end) then
		applyStageUpgrades()
		Notice.send(player, `ステージ強化：{upgrade.name}！（みんなに効く）`)
	end
end

-- クライアントからのお願い。値は信用せず、型・中身・回数を確かめる
local function onRequestPurchase(player: Player, kind: unknown, key: unknown)
	if typeof(kind) ~= "string" or typeof(key) ~= "string" then
		return
	end
	local now = os.clock()
	if now - (lastRequest[player] or 0) < Config.ShopRequestCooldown then
		return
	end
	lastRequest[player] = now
	if kind == "weapon" then
		buyWeapon(player, key)
	elseif kind == "upgrade" then
		upgradeWeapon(player, key)
	elseif kind == "stage" then
		buyStageUpgrade(player, key)
	end
end

-- 朝：越えた夜の報酬と自己ベスト
local function onMorning(night: number)
	local players = Players:GetPlayers()
	-- 貢献：追い返した数＋納めた光。いちばん多い人を +50%、ほかは割合で（最低でも基本の報酬）
	local scores: { [Player]: number } = {}
	local topScore = 0
	for _, player in players do
		local score = ((player:GetAttribute("RepelledCount") :: number?) or 0)
			+ ((player:GetAttribute("DeliveredLight") :: number?) or 0)
		scores[player] = score
		topScore = math.max(topScore, score)
	end
	local base = ProgressService.getNightReward(night)
	for _, player in players do
		local share = if topScore > 0 then scores[player] / topScore else 0
		local reward = math.floor(base * (1 + Config.ContributionBonusMax * share) * rewardMultiplier(player) + 0.5)
		ProgressService.addFujyu(player, reward)
		local isNewBest = false
		store.update(player, function(data)
			if night > data.bestNight then
				data.bestNight = night
				isNewBest = true
			end
		end)
		local data = store.get(player)
		if data then
			player:SetAttribute("BestNight", data.bestNight)
			RankingService.submit(player, data.bestNight)
		end
		Notice.send(
			player,
			`{night}夜を越えた！ ふじゅ～ +{reward}{if isNewBest then "（自己ベスト更新！）" else ""}`
		)
	end
end

local function onLoaded(player: Player, data: { [string]: any })
	local isFirst = data.bestNight == 0 and data.fujyu == 0
	Analytics.log(player, "session_start", 1, { if isFirst then "first" else "returning" })
	publish(player, data)
	player:SetAttribute("IsDataLoaded", true)
	for _, weaponKey in Config.WeaponOrder do
		if (data.weapons[weaponKey] or 0) > 0 then
			Weapons.giveNow(player, weaponKey)
		end
	end
	applyStageUpgrades()
	if store.isSaveDisabled(player) and not RunService:IsStudio() then
		Notice.send(player, "データを読み込めなかったので、今回の記録は保存されません")
	end
end

function ProgressService:Start()
	store.onLoaded:Connect(onLoaded)
	store.start()

	Remotes.getEvent(Remotes.REQUEST_PURCHASE).OnServerEvent:Connect(onRequestPurchase)
	local openShop = Remotes.getEvent(Remotes.OPEN_SHOP)

	local map = workspace:WaitForChild("Map")
	local stall = map:WaitForChild("ShopStall", 10)
	if stall and stall:IsA("BasePart") then
		PadTouch.connect(stall, function(player: Player)
			openShop:FireClient(player)
		end)
	else
		warn("[ProgressService] Map.ShopStall が見つかりません")
	end

	PhaseService.phaseChanged:Connect(function(phase: string, night: number)
		if phase == "morning" then
			onMorning(night)
		end
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		joinedAt[player] = os.clock()
	end)
	for _, player in Players:GetPlayers() do
		joinedAt[player] = os.clock()
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		-- 遊んだ時間（秒）と、抜けたときの夜
		local seconds = math.floor(os.clock() - (joinedAt[player] or os.clock()))
		Analytics.log(player, "session_end", seconds, { tostring(PhaseService:getNight()) })
		joinedAt[player] = nil
		lastRequest[player] = nil
		-- 抜けた人のステージ強化は外す（PlayerData の片付けより後に見直す）
		task.defer(applyStageUpgrades)
	end)
end

return ProgressService
