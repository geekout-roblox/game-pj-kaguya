--!strict
-- 応援の光（試作の指示書 v1「③光を集めて運ぶ」／ docs/PR_PLAN.md ②）。
-- 昼：湧き場所（Workspace.Map.LightSpawn1〜8）に光が湧く。触れると拾う（一度に持てる数まで）。
--     集光器（Workspace.Map.Collector）に触れると、持っている光を全部納める。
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
local spawnPoints: { BasePart } = {}
local orbsBySpawn: { [BasePart]: { BasePart } } = {}
local storedLight = 0
local hasCarryPass: { [Player]: boolean } = {}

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

-- 光100個ごとに +10%、最大 +50%（Config.Light）
function CheerLightService.getBuff(stored: number): number
	local steps = math.floor(stored / Config.Light.BuffPer)
	return math.min(Config.Light.BuffMax, steps * Config.Light.BuffStep)
end

function CheerLightService.getStoredLight(): number
	return storedLight
end

local function setStored(amount: number)
	storedLight = amount
	ReplicatedStorage:SetAttribute("StoredLight", amount)
end

local function clearOrbs()
	for spawnPoint, orbs in orbsBySpawn do
		for _, orb in orbs do
			orb:Destroy()
		end
		orbsBySpawn[spawnPoint] = {}
	end
end

local function removeOrb(spawnPoint: BasePart, orb: BasePart)
	local orbs = orbsBySpawn[spawnPoint]
	local index = table.find(orbs, orb)
	if index then
		table.remove(orbs, index)
	end
	orb:Destroy()
end

local function onOrbTouched(spawnPoint: BasePart, orb: BasePart, hit: BasePart)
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
	removeOrb(spawnPoint, orb)
	player:SetAttribute("CarriedLight", carried + 1)
	Analytics.log(player, "light_collected", 1)
end

local function spawnOrb(spawnPoint: BasePart)
	local orbs = orbsBySpawn[spawnPoint]
	if #orbs >= Config.Light.MaxOrbsPerSpawn then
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
	local offset = Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
	orb.Position = spawnPoint.Position + Vector3.new(0, ORB_HEIGHT, 0) + offset
	orb.Parent = orbFolder
	table.insert(orbs, orb)
	orb.Touched:Connect(function(hit: BasePart)
		onOrbTouched(spawnPoint, orb, hit)
	end)
end

local function onCollectorStepped(player: Player)
	if PhaseService:getPhase() ~= "day" then
		return
	end
	local carried = getCarried(player)
	if carried <= 0 then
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
	for index = 1, Config.Light.SpawnPointCount do
		local spawnPoint = map:WaitForChild(`LightSpawn{index}`, 10)
		if spawnPoint and spawnPoint:IsA("BasePart") then
			table.insert(spawnPoints, spawnPoint)
			orbsBySpawn[spawnPoint] = {}
		else
			warn(`[CheerLightService] Map.LightSpawn{index} が見つかりません`)
		end
	end
	local collector = map:WaitForChild("Collector", 10)
	if collector and collector:IsA("BasePart") then
		PadTouch.connect(collector, onCollectorStepped)
	else
		warn("[CheerLightService] Map.Collector が見つかりません")
	end

	Players.PlayerAdded:Connect(setUpPlayer)
	for _, player in Players:GetPlayers() do
		setUpPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		hasCarryPass[player] = nil
	end)

	PhaseService.phaseChanged:Connect(onPhaseChanged)

	-- 昼のあいだ、湧き場所ごとに一定間隔で光を湧かせる
	while true do
		task.wait(Config.Light.SpawnInterval)
		if PhaseService:getPhase() == "day" then
			for _, spawnPoint in spawnPoints do
				spawnOrb(spawnPoint)
			end
		end
	end
end

return CheerLightService
