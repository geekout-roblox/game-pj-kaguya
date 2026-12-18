--!strict
-- 応援の光（試作の指示書 v1「③光を集めて運ぶ」／ docs/PR_PLAN.md ②）。
-- 昼：街（Workspace.Map.map_town_01）の中のランダムな場所に光が湧く（ステージのまわりは除く）。触れると拾う（一度に持てる数まで）。
--     集光器（Workspace.Map.Collector）か、その手前の受付エリア（CollectorZone）に触れると、持っている光を全部納める。
--     光を持っていない・昼ではないときは、案内のお知らせを出す。
-- 夜の始まり：納めた光の合計から「ライブの光」の強さ（全員の攻撃力ボーナス）を決める。
-- 次の昼の始まり：納めた光・持っている光・ライブの光をリセットする。
-- 状態は属性で公開する：
--   ReplicatedStorage … StoredLight（納めた合計）、LightBuff（攻撃力ボーナス 0〜0.5）
--   Player           … CarriedLight（持っている数）、CarryLimit（持てる数）、DeliveredLight（その回に納めた数）
-- 判定・数の増減はすべてサーバーで行う。

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Products = require(ReplicatedStorage.Shared.Products)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)
local PadTouch = require(script.Parent.Parent.PadTouch)
local PhaseService = require(script.Parent.PhaseService)

local ORB_SIZE = 2.5
local ORB_HEIGHT = 3
local ORB_COLORS = {
	Color3.fromRGB(255, 122, 200),
	Color3.fromRGB(95, 227, 255),
	Color3.fromRGB(255, 211, 107),
}

local CheerLightService = {}

local orbFolder: Folder
local townFloor: BasePart? = nil
local orbs: { BasePart } = {}
local storedLight = 0
local hasCarryPass: { [Player]: boolean } = {}
local lastHintTime: { [Player]: number } = {}

local function getCarried(player: Player): number
	return (player:GetAttribute("CarriedLight") :: number?) or 0
end

local function getCarryLimit(player: Player): number
	local limit = Config.Light.CarryLimit
	if hasCarryPass[player] then
		limit += Config.Light.CarryLimitPassBonus
	end
	return limit
end

-- 光100個ごとに +10%、最大 +50%（Config.Light）。集光器の容量（ステージ強化）で上限が広がる
local buffMaxBonus = 0

function CheerLightService.setBuffMaxBonus(bonus: number)
	buffMaxBonus = math.max(0, bonus)
end

function CheerLightService.getBuff(stored: number): number
	local steps = math.floor(stored / Config.Light.BuffPer)
	return math.min(Config.Light.BuffMax * (1 + buffMaxBonus), steps * Config.Light.BuffStep)
end

function CheerLightService.getStoredLight(): number
	return storedLight
end

local function setStored(amount: number)
	storedLight = amount
	ReplicatedStorage:SetAttribute("StoredLight", amount)
end

local function clearOrbs()
	for _, orb in orbs do
		orb:Destroy()
	end
	table.clear(orbs)
end

local function removeOrb(orb: BasePart)
	local index = table.find(orbs, orb)
	if index then
		table.remove(orbs, index)
	end
	orb:Destroy()
end

local function onOrbTouched(orb: BasePart, hit: BasePart)
	if orb.Parent == nil or PhaseService:getPhase() ~= "day" then
		return
	end
	local character = hit.Parent
	local player = if character then Players:GetPlayerFromCharacter(character) else nil
	if player == nil then
		return
	end
	local carried = getCarried(player)
	if carried >= getCarryLimit(player) then
		return
	end
	removeOrb(orb)
	player:SetAttribute("CarriedLight", carried + 1)
	Analytics.log(player, "light_collected", 1)
end

-- 街の床の上で、ステージのまわり（Config.Light.NoSpawnArea）を除いたランダムな場所
local function pickRandomPosition(floor: BasePart): Vector3?
	local margin = Config.Light.EdgeMargin
	local area = Config.Light.NoSpawnArea
	local halfX = math.max(0, floor.Size.X / 2 - margin)
	local halfZ = math.max(0, floor.Size.Z / 2 - margin)
	for _ = 1, 10 do
		local x = floor.Position.X + (math.random() * 2 - 1) * halfX
		local z = floor.Position.Z + (math.random() * 2 - 1) * halfZ
		local isInNoSpawnArea = x >= area.minX and x <= area.maxX and z >= area.minZ and z <= area.maxZ
		if not isInNoSpawnArea then
			return Vector3.new(x, floor.Position.Y + floor.Size.Y / 2 + ORB_HEIGHT, z)
		end
	end
	return nil
end

local function spawnOrb()
	local floor = townFloor
	if floor == nil or #orbs >= Config.Light.MaxOrbsOnMap then
		return
	end
	local position = pickRandomPosition(floor)
	if position == nil then
		return
	end
	local orb = Instance.new("Part")
	orb.Name = "item_cheer_light"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(ORB_SIZE, ORB_SIZE, ORB_SIZE)
	orb.Material = Enum.Material.Neon
	orb.Color = ORB_COLORS[math.random(1, #ORB_COLORS)]
	orb.Anchored = true
	orb.CanCollide = false
	orb.Position = position
	orb.Parent = orbFolder
	table.insert(orbs, orb)
	orb.Touched:Connect(function(hit: BasePart)
		onOrbTouched(orb, hit)
	end)
end

-- 納められないときの案内（続けて出すぎないよう、プレイヤーごとに間隔を空ける）
local function sendHint(player: Player, text: string)
	local now = os.clock()
	if now - (lastHintTime[player] or 0) < Config.Light.HintCooldownSeconds then
		return
	end
	lastHintTime[player] = now
	Notice.send(player, text)
end

local function onCollectorStepped(player: Player)
	if PhaseService:getPhase() ~= "day" then
		sendHint(player, "光を納められるのは昼のあいだだけ！")
		return
	end
	local carried = getCarried(player)
	if carried <= 0 then
		sendHint(player, "街に浮かぶ光を拾ってから来よう！")
		return
	end
	player:SetAttribute("CarriedLight", 0)
	local delivered = ((player:GetAttribute("DeliveredLight") :: number?) or 0) + carried
	player:SetAttribute("DeliveredLight", delivered)
	setStored(storedLight + carried)
	Notice.send(player, `光を{carried}個納めた！（みんなで {storedLight} 個）`)
	Analytics.log(player, "light_delivered", carried)
end

local function resetForNewDay()
	clearOrbs()
	setStored(0)
	ReplicatedStorage:SetAttribute("LightBuff", 0)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("CarriedLight", 0)
		player:SetAttribute("DeliveredLight", 0)
	end
end

local function onPhaseChanged(phase: string)
	if phase == "day" then
		resetForNewDay()
	elseif phase == "night" then
		-- 夜は光が湧かない。納めた光でライブの光の強さが決まる
		clearOrbs()
		ReplicatedStorage:SetAttribute("LightBuff", CheerLightService.getBuff(storedLight))
	end
end

local function checkCarryPass(player: Player)
	local passId = Products.GamePasses.CARRY_PLUS2.id
	if passId == 0 then
		hasCarryPass[player] = false
	else
		local ok, owns = pcall(function()
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end)
		hasCarryPass[player] = ok and owns == true
	end
	if player.Parent then
		player:SetAttribute("CarryLimit", getCarryLimit(player))
	end
end

-- ゲームパスを買った直後に呼ぶ（MonetizationService）
function CheerLightService.refreshCarryPass(player: Player)
	checkCarryPass(player)
end

local function setUpPlayer(player: Player)
	player:SetAttribute("CarriedLight", 0)
	player:SetAttribute("DeliveredLight", 0)
	player:SetAttribute("CarryLimit", Config.Light.CarryLimit)
	task.spawn(checkCarryPass, player)
end

function CheerLightService:Init()
	orbFolder = Instance.new("Folder")
	orbFolder.Name = "CheerLights"
	orbFolder.Parent = workspace
	setStored(0)
	ReplicatedStorage:SetAttribute("LightBuff", 0)
end

function CheerLightService:Start()
	-- 仮マップ（PlaceholderMapService）や world/ のマップができるまで待つ
	local map = workspace:WaitForChild("Map")
	local floor = map:WaitForChild("map_town_01", 10)
	if floor and floor:IsA("BasePart") then
		townFloor = floor
	else
		warn("[CheerLightService] Map.map_town_01 が見つかりません")
	end
	-- 集光器そのものと、その手前の地面の受付エリア（CollectorZone）のどちらに触れても納められる
	local isConnected = false
	for _, name in { "Collector", "CollectorZone" } do
		local part = map:WaitForChild(name, 10)
		if part and part:IsA("BasePart") then
			PadTouch.connect(part, onCollectorStepped)
			isConnected = true
		end
	end
	if not isConnected then
		warn("[CheerLightService] Map.Collector / Map.CollectorZone が見つかりません")
	end

	Players.PlayerAdded:Connect(setUpPlayer)
	for _, player in Players:GetPlayers() do
		setUpPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		hasCarryPass[player] = nil
		lastHintTime[player] = nil
	end)

	PhaseService.phaseChanged:Connect(onPhaseChanged)

	-- 昼のあいだ、一定間隔で街のランダムな場所に光を湧かせる
	while true do
		task.wait(Config.Light.SpawnInterval)
		if PhaseService:getPhase() == "day" then
			spawnOrb()
		end
	end
end

return CheerLightService
