--!strict
-- 月の使い（試作の指示書 v1「④月の使い」「⑤ライブゲージ」／ docs/PR_PLAN.md ③）。
-- 夜になると、ステージを中心にした大きな円の上のいろいろな場所から出て、まっすぐステージへ浮かんで進む
-- （企画変更ログ 2026-12-02「通り道3本ではなく、いろいろな場所から出す」）。
-- ステージに着くと PhaseService:damageLiveGauge() でライブゲージを減らし、消える。
-- 武器で体力を0にすると「キラキラ消えて月へ帰る」（血・倒れる表現は使わない）。
-- 種類：ザコ（small）、提灯持ち（lantern・4夜目から）、満月ボス（boss・7夜ごと。回を重ねるごとに体力が増える）。
-- 数・速さは Config.NightTable（1〜7夜）と Config.EndlessGrowth（8夜目以降）、人数補正は Config.Messenger.PlayerScale。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Analytics = require(script.Parent.Parent.Analytics)
local Notice = require(script.Parent.Parent.Notice)
local PhaseService = require(script.Parent.PhaseService)

export type Messenger = {
	kind: string,
	model: Model,
	root: BasePart,
	health: number,
	maxHealth: number,
	speed: number,
	floatHeight: number, -- 地面からの高さ（大きい使いほど高い）
	position: Vector3, -- 地面の高さでの位置（y = 0）
	direction: Vector3, -- ステージへ向かう向き（y = 0 の単位ベクトル）
	isAlive: boolean,
	healthBar: Frame,
}

local ROBE_COLOR = Color3.fromRGB(244, 244, 250)
local MASK_COLOR = Color3.fromRGB(255, 255, 255)
local EYE_COLOR = Color3.fromRGB(58, 47, 107)

local MessengerService = {}

local folder: Folder
local stageCenter = Vector3.new(0, 0, -80)
local messengers: { Messenger } = {}
local repelledCallbacks: { (Player, string) -> () } = {}

-- 使いを追い返したときに呼ぶ処理を登録する（サビゲージ・報酬などで使う）
function MessengerService.onRepelled(callback: (Player, string) -> ())
	table.insert(repelledCallbacks, callback)
end

function MessengerService.getAlive(): { Messenger }
	local alive = {}
	for _, messenger in messengers do
		if messenger.isAlive then
			table.insert(alive, messenger)
		end
	end
	return alive
end

-- その夜に出すザコの数・提灯持ちの数・速さの倍率（8夜目以降は計算式で伸ばす）
function MessengerService.getNightPlan(night: number): (number, number, number)
	local tableSize = #Config.NightTable
	if night <= tableSize then
		local row = Config.NightTable[night]
		return row.small, row.lantern, row.speedMul
	end
	local last = Config.NightTable[tableSize]
	local extraNights = night - tableSize
	local added = Config.EndlessGrowth.AddEnemies * extraNights
	local addedLantern = math.floor(added * Config.EndlessGrowth.LanternShare)
	local addedSmall = added - addedLantern
	local speedMul = math.min(Config.Messenger.SpeedCap, last.speedMul + Config.EndlessGrowth.SpeedStep * extraNights)
	-- 7夜目の表は満月の夜（提灯持ち 0）なので、提灯持ちは 6夜目の数を土台にする
	local lanternBase = Config.NightTable[tableSize - 1].lantern
	return last.small + addedSmall, lanternBase + addedLantern, speedMul
end

-- 満月ボスの体力（7夜目は基本の体力、14夜目は +50%、21夜目は +100% …）
function MessengerService.getBossHealth(night: number): number
	local bossIndex = math.max(1, math.floor(night / Config.Messenger.BossEveryNights))
	return Config.Messenger.Types.boss.health * (1 + Config.Messenger.BossHealthGrowth * (bossIndex - 1))
end

local function getPlayerScale(): number
	local count = math.clamp(#Players:GetPlayers(), 1, Config.MaxPlayers)
	return Config.Messenger.PlayerScale[count] or 1
end

local function makePart(parent: Instance, name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- 仮の見た目：白い装束（円すいに近い円柱）＋表情のない仮面＋細い目。オリジナルの形
local function buildModel(kind: string): (Model, BasePart, Frame)
	local model = Instance.new("Model")
	model.Name = `enemy_messenger_{kind}`

	local robe = makePart(model, "Robe", Vector3.new(4, 2.6, 2.6), ROBE_COLOR)
	robe.Shape = Enum.PartType.Cylinder
	robe.CFrame = CFrame.Angles(0, 0, math.rad(90))
	robe.Transparency = 0.1

	local head = makePart(model, "Head", Vector3.new(2, 2, 2), ROBE_COLOR)
	head.Shape = Enum.PartType.Ball
	head.CFrame = CFrame.new(0, 2.6, 0)

	local mask = makePart(model, "Mask", Vector3.new(1.4, 1.6, 0.2), MASK_COLOR)
	mask.Material = Enum.Material.Glass
	mask.CFrame = CFrame.new(0, 2.6, -0.95)

	for _, x in { -0.35, 0.35 } do
		local eye = makePart(model, "Eye", Vector3.new(0.45, 0.08, 0.05), EYE_COLOR)
		eye.CFrame = CFrame.new(x, 2.75, -1.07)
	end

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(200, 190, 255)
	glow.Range = 8
	glow.Brightness = 1
	glow.Parent = robe

	if kind == "lantern" then
		-- 提灯を前に提げる
		local lantern = makePart(model, "Lantern", Vector3.new(0.9, 1.2, 0.9), Color3.fromRGB(255, 211, 107))
		lantern.Material = Enum.Material.Neon
		lantern.CFrame = CFrame.new(0.9, 0.2, -1.6)
		local lanternLight = Instance.new("PointLight")
		lanternLight.Color = Color3.fromRGB(255, 211, 107)
		lanternLight.Range = 10
		lanternLight.Parent = lantern
	elseif kind == "boss" then
		-- 頭の上に月の輪
		local halo = makePart(model, "Halo", Vector3.new(0.15, 3, 3), Color3.fromRGB(255, 236, 170))
		halo.Shape = Enum.PartType.Cylinder
		halo.Material = Enum.Material.Neon
		halo.CFrame = CFrame.new(0, 4.1, 0.3) * CFrame.Angles(0, 0, math.rad(90))
		halo.Transparency = 0.2
	end

	-- 向きと位置は WorldPivot（足元の中心）を基準に動かす。PrimaryPart は使わない（円柱の向きが変わるため）
	model.WorldPivot = CFrame.new()

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "HealthBar"
	billboard.Size = UDim2.fromOffset(60, 8)
	billboard.StudsOffset = Vector3.new(0, 4.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = head
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 22, 70)
	back.BorderSizePixel = 0
	back.Parent = billboard
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 211, 107)
	fill.BorderSizePixel = 0
	fill.Parent = back
	billboard.Parent = model

	local scale = Config.Messenger.Types[kind].scale or 1
	if scale ~= 1 then
		model:ScaleTo(scale)
	end

	return model, robe, fill
end

-- キラキラ消えて月へ帰る（上へ浮かびながら透明になる）
local function vanish(messenger: Messenger)
	local model = messenger.model
	local healthBar = model:FindFirstChild("HealthBar")
	if healthBar then
		healthBar:Destroy()
	end
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 244, 207), Color3.fromRGB(95, 227, 255))
	sparkle.Speed = NumberRange.new(4, 8)
	sparkle.Lifetime = NumberRange.new(0.4, 0.8)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Enabled = false
	sparkle.Parent = messenger.root
	sparkle:Emit(24)

	local info = TweenInfo.new(Config.Messenger.VanishSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			TweenService:Create(descendant, info, {
				Transparency = 1,
				CFrame = descendant.CFrame + Vector3.new(0, 8, 0),
			}):Play()
		end
	end
	task.delay(Config.Messenger.VanishSeconds + 0.6, function()
		model:Destroy()
	end)
end

local function removeMessenger(messenger: Messenger)
	messenger.isAlive = false
	local index = table.find(messengers, messenger)
	if index then
		table.remove(messengers, index)
	end
end

-- 武器から呼ぶ。体力が0になったら true を返す
function MessengerService.damage(messenger: Messenger, amount: number, player: Player?): boolean
	if not messenger.isAlive or amount <= 0 or amount ~= amount then
		return false
	end
	messenger.health = math.max(0, messenger.health - amount)
	messenger.healthBar.Size = UDim2.fromScale(messenger.health / messenger.maxHealth, 1)
	if messenger.health > 0 then
		return false
	end
	removeMessenger(messenger)
	vanish(messenger)
	if player then
		player:SetAttribute("RepelledCount", ((player:GetAttribute("RepelledCount") :: number?) or 0) + 1)
		Analytics.log(player, "messenger_repelled", 1, { messenger.kind })
		for _, callback in repelledCallbacks do
			task.spawn(callback, player, messenger.kind)
		end
	end
	return true
end

local function getPivot(messenger: Messenger, bob: number): CFrame
	local position = messenger.position + Vector3.new(0, messenger.floatHeight + bob, 0)
	return CFrame.lookAt(position, position + messenger.direction)
end

-- 街側を中心に、左右 SpawnArcDegrees の範囲のランダムな方向から出す
local function pickSpawnPosition(): Vector3
	local halfArc = math.rad(Config.Messenger.SpawnArcDegrees) / 2
	local angle = (math.random() * 2 - 1) * halfArc
	local radius = Config.Messenger.SpawnRadius
	return stageCenter + Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius)
end

-- スピーカーなどで、ステージから遠ざける向きに押し返す（ボスは押し返されにくい）
function MessengerService.pushBack(messenger: Messenger, distance: number)
	if not messenger.isAlive or distance <= 0 then
		return
	end
	local resistance = if messenger.kind == "boss" then 0.2 else 1
	messenger.position -= messenger.direction * distance * resistance
end

function MessengerService.getStageCenter(): Vector3
	return stageCenter
end

local function spawnMessenger(kind: string, speedMul: number, health: number?)
	local stats = Config.Messenger.Types[kind]
	local maxHealth = health or stats.health
	local scale = stats.scale or 1
	local model, root, healthBar = buildModel(kind)
	local position = pickSpawnPosition()
	local messenger: Messenger = {
		kind = kind,
		model = model,
		root = root,
		health = maxHealth,
		maxHealth = maxHealth,
		speed = stats.speed * speedMul,
		floatHeight = Config.Messenger.FloatHeight + 2 * (scale - 1),
		position = position,
		direction = (stageCenter - position).Unit,
		isAlive = true,
		healthBar = healthBar,
	}
	model:PivotTo(getPivot(messenger, 0))
	model.Parent = folder
	table.insert(messengers, messenger)
end

local function onReachedStage(messenger: Messenger)
	removeMessenger(messenger)
	local damage = Config.LiveGauge.Damage[messenger.kind] or 0
	PhaseService:damageLiveGauge(damage)
	for _, player in Players:GetPlayers() do
		Analytics.log(player, "live_gauge_damaged", PhaseService:getLiveGauge(), { messenger.kind })
	end
	vanish(messenger)
end

local function clearAll()
	for _, messenger in table.clone(messengers) do
		removeMessenger(messenger)
		vanish(messenger)
	end
end

local function getNightDuration(): number
	if RunService:IsStudio() and Config.Debug.FastPhases then
		return Config.Debug.FastNight
	end
	return Config.Phase.NightDuration
end

local function runNight(night: number)
	local smallCount, lanternCount, speedMul = MessengerService.getNightPlan(night)
	local scale = getPlayerScale()
	local queue: { string } = {}
	for _ = 1, math.max(1, math.floor(smallCount * scale + 0.5)) do
		table.insert(queue, "small")
	end
	for _ = 1, math.floor(lanternCount * scale + 0.5) do
		table.insert(queue, math.random(1, #queue + 1), "lantern")
	end
	-- 満月の夜は、出てくる列のまんなかで満月ボスが現れる
	local bossIndex = if PhaseService:isBossNight() then math.max(1, math.floor(#queue / 2)) else 0

	local window = getNightDuration() * Config.Messenger.SpawnWindowRatio
	local interval = window / math.max(1, #queue)
	for index, kind in queue do
		if PhaseService:getPhase() ~= "night" then
			return
		end
		spawnMessenger(kind, speedMul)
		if index == bossIndex then
			spawnMessenger("boss", speedMul, MessengerService.getBossHealth(night))
			for _, player in Players:GetPlayers() do
				Notice.send(player, "満月の使いが現れた！ みんなで光を集中させよう！")
			end
		end
		task.wait(interval)
	end
end

local function onPhaseChanged(phase: string, night: number)
	if phase == "night" then
		for _, player in Players:GetPlayers() do
			player:SetAttribute("RepelledCount", 0)
		end
		task.spawn(runNight, night)
	else
		-- 朝になったら、残っている使いは月へ帰る（ゲージは減らさない）
		clearAll()
	end
end

local function step(deltaTime: number)
	local now = os.clock()
	for _, messenger in table.clone(messengers) do
		if messenger.isAlive then
			messenger.position += messenger.direction * messenger.speed * deltaTime
			if (messenger.position - stageCenter).Magnitude <= Config.Messenger.StageReachRadius then
				onReachedStage(messenger)
			else
				local bob = math.sin(now * 2 + messenger.position.X) * 0.4
				messenger.model:PivotTo(getPivot(messenger, bob))
			end
		end
	end
end

function MessengerService:Init()
	folder = Instance.new("Folder")
	folder.Name = "Messengers"
	folder.Parent = workspace
end

function MessengerService:Start()
	local map = workspace:WaitForChild("Map")
	local stage = map:WaitForChild("map_stage_01", 10)
	if stage and stage:IsA("BasePart") then
		stageCenter = Vector3.new(stage.Position.X, 0, stage.Position.Z)
	else
		warn(
			"[MessengerService] Map.map_stage_01 が見つかりません。ステージの位置を (0, 0, -80) とします"
		)
	end
	PhaseService.phaseChanged:Connect(onPhaseChanged)
	RunService.Heartbeat:Connect(step)
end

return MessengerService
