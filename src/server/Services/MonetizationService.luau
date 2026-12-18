--!strict
-- 課金（試作の指示書 v1「⑧課金」／ docs/PR_PLAN.md ⑥）。価格は仮で、本番の商品作成・価格設定・公開は人が行う。
-- 商品ID は src/shared/Products.luau（ID が 0 の商品は無効）。
--
-- デベロッパープロダクト：MarketplaceService.ProcessReceipt で処理する。
--   付与と「処理済みの記録（PurchaseId）」をプレイヤーデータに一緒に入れて保存し、保存できたら PurchaseGranted を返す。
--   保存できなかったら NotProcessedYet（Roblox があとで再送する）。同じ PurchaseId は二度付与しない。
--   - ふじゅ～パック小・中・大：ふじゅ～を足す
--   - 復活：ゲームオーバーの待ち時間なら、その夜をやり直す。間に合わなかったときは「復活券」として持ち越し、
--     次に負けたとき自動で使う（Robux を無駄にしないため）
--   - サビすぐ発動：夜なら今すぐ、夜でなければ次の夜の始まりに出す
-- ゲームパス：持っているかを入室時と購入直後に確かめ、プレイヤーの属性 Pass_<キー> に書く
--   - ふじゅ～2倍：夜の報酬を2倍（ProgressService.setRewardMultiplier）
--   - 光を運ぶ量＋2：CheerLightService が確かめる
--   - 月光級のネオンソード：NeonSwordService が属性を見て、見た目と攻撃力を変える
-- ガチャ（有料ランダム）は入れない。

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Products)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)
local Weapons = require(script.Parent.Parent.Weapons)
local CheerLightService = require(script.Parent.CheerLightService)
local PhaseService = require(script.Parent.PhaseService)
local ProgressService = require(script.Parent.ProgressService)
local SabiService = require(script.Parent.SabiService)

type Handler = (player: Player, data: { [string]: any }) -> ()

local MonetizationService = {}

local productKeyById: { [number]: string } = {}
local passKeyById: { [number]: string } = {}

local function ownsPass(player: Player, passKey: string): boolean
	return player:GetAttribute(`Pass_{passKey}`) == true
end

-- 持っているゲームパスを確かめて属性に書く
local function checkPasses(player: Player)
	for passKey, pass in Products.GamePasses do
		local isOwned = false
		if pass.id ~= 0 then
			local ok, result = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			isOwned = ok and result == true
		end
		if player.Parent then
			player:SetAttribute(`Pass_{passKey}`, isOwned)
		end
	end
end

-- 持ち替え：今の道具を消して、新しい見た目で渡し直す
local function regiveSword(player: Player)
	local toolName = Weapons.toolName("neon_sword")
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		local tool = if container then container:FindFirstChild(toolName) else nil
		if tool then
			tool:Destroy()
		end
	end
	Weapons.giveNow(player, "neon_sword")
end

-- デベロッパープロダクトを買ったときの中身（data への変更と、その場の効果）
local handlers: { [string]: Handler } = {
	FUJYU_PACK_S = function(_player, data)
		data.fujyu += Products.DevProducts.FUJYU_PACK_S.amount
	end,
	FUJYU_PACK_M = function(_player, data)
		data.fujyu += Products.DevProducts.FUJYU_PACK_M.amount
	end,
	FUJYU_PACK_L = function(_player, data)
		data.fujyu += Products.DevProducts.FUJYU_PACK_L.amount
	end,
	REVIVE = function(player, data)
		Analytics.log(player, "revive_purchased", PhaseService:getNight())
		if PhaseService:revive() then
			return
		end
		data.reviveTickets = (data.reviveTickets or 0) + 1
		task.defer(
			Notice.send,
			player,
			"復活が間に合わなかったので「復活券」にしたよ。次に負けたとき自動で使われます"
		)
	end,
	SABI_NOW = function(player)
		task.defer(SabiService.triggerOrQueue, player)
	end,
}

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local productKey = productKeyById[info.ProductId]
	if player == nil or productKey == nil then
		if productKey == nil then
			warn(`[MonetizationService] 知らない商品ID: {info.ProductId}`)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local isNew = false
	local result = ProgressService.grantOnce(player, info.PurchaseId, function(data)
		isNew = true
		handlers[productKey](player, data)
	end)
	if isNew then
		local product = Products.DevProducts[productKey]
		Analytics.log(player, "robux_purchase", info.CurrencySpent or product.robux, { productKey })
		Notice.send(player, `{product.name}を受け取った！`)
	end
	return if result == "granted"
		then Enum.ProductPurchaseDecision.PurchaseGranted
		else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function onPassPurchaseFinished(player: Player, passId: number, isPurchased: boolean)
	local passKey = passKeyById[passId]
	if not isPurchased or passKey == nil then
		return
	end
	-- 買った直後は UserOwnsGamePassAsync がまだ古いことがあるので、そのまま持っている扱いにする
	player:SetAttribute(`Pass_{passKey}`, true)
	Analytics.log(player, "robux_purchase", Products.GamePasses[passKey].robux, { passKey })
	Notice.send(player, `{Products.GamePasses[passKey].name}を手に入れた！`)
	if passKey == "CARRY_PLUS2" then
		CheerLightService.refreshCarryPass(player)
	elseif passKey == "MOONLIGHT_NEON_SWORD" then
		regiveSword(player)
	end
end

-- ゲームオーバーになったとき、復活券を持っている人がいれば自動で使う
local function useReviveTicket()
	if not PhaseService:canRevive() then
		return
	end
	for _, player in Players:GetPlayers() do
		local isUsed = false
		ProgressService.useItem(player, function(data)
			if (data.reviveTickets or 0) > 0 and PhaseService:revive() then
				data.reviveTickets -= 1
				isUsed = true
			end
		end)
		if isUsed then
			for _, other in Players:GetPlayers() do
				Notice.send(other, `{player.DisplayName}の復活券を使った！`)
			end
			return
		end
	end
end

function MonetizationService:Init()
	for key, product in Products.DevProducts do
		if product.id ~= 0 then
			productKeyById[product.id] = key
		end
	end
	for key, pass in Products.GamePasses do
		if pass.id ~= 0 then
			passKeyById[pass.id] = key
		end
	end
end

function MonetizationService:Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassPurchaseFinished)

	ProgressService.setRewardMultiplier(function(player: Player)
		return if ownsPass(player, "FUJYU_X2") then 2 else 1
	end)

	local function setUp(player: Player)
		checkPasses(player)
		if ownsPass(player, "MOONLIGHT_NEON_SWORD") then
			regiveSword(player)
		end
	end
	Players.PlayerAdded:Connect(setUp)
	for _, player in Players:GetPlayers() do
		task.spawn(setUp, player)
	end

	PhaseService.phaseChanged:Connect(function(phase: string)
		if phase == "gameover" then
			task.defer(useReviveTicket)
		end
	end)
end

return MonetizationService
