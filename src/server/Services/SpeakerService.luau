--!strict
-- スピーカー（試作の指示書 v1「⑥武器3つ」の設置武器）。
-- 夜のあいだに振る（タップ・クリック）と、自分の前の地面にスピーカーを置く（1人1台。置き直すと前のものは消える）。
-- 置いたスピーカーは一定間隔で音の波を出し、半径内の月の使いにダメージを与えて少し押し返す。
-- 朝になると片付ける。判定はすべてサーバー。
-- ショップで買った人がスポーン時に持つ（強化Lvで攻撃力が上がる）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Notice = require(script.Parent.Parent.Notice)
local Weapons = require(script.Parent.Parent.Weapons)
local MessengerService = require(script.Parent.MessengerService)
local PhaseService = require(script.Parent.PhaseService)

local TOOL_NAME = "weapon_speaker"
local RING_COLORS = { Color3.fromRGB(255, 122, 200), Color3.fromRGB(95, 227, 255) }

local SpeakerService = {}

local folder: Folder
local speakers: { [Player]: Model } = {}
local lastPlaced: { [Player]: number } = {}

local function removeSpeaker(player: Player)
	local speaker = speakers[player]
	if speaker then
		speaker:Destroy()
		speakers[player] = nil
	end
end

local function showRing(center: Vector3)
	local stats = Config.Weapons.speaker
	local ring = Instance.new("Part")
	ring.Name = "SoundWave"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = RING_COLORS[math.random(1, #RING_COLORS)]
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Transparency = 0.3
	ring.Parent = folder
	local tween = TweenService:Create(ring, TweenInfo.new(0.5), {
		Size = Vector3.new(0.3, stats.radius * 2, stats.radius * 2),
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		ring:Destroy()
	end)
end

local function buildSpeakerModel(position: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "weapon_speaker_placed"
	local box = Instance.new("Part")
	box.Name = "Box"
	box.Size = Vector3.new(3, 4, 3)
	box.Color = Color3.fromRGB(58, 47, 107)
	box.Anchored = true
	box.CanCollide = false
	box.Position = position + Vector3.new(0, 2, 0)
	box.Parent = model
	local cone = Instance.new("Part")
	cone.Name = "Cone"
	cone.Shape = Enum.PartType.Cylinder
	cone.Size = Vector3.new(0.3, 2.2, 2.2)
	cone.Material = Enum.Material.Neon
	cone.Color = RING_COLORS[2]
	cone.Anchored = true
	cone.CanCollide = false
	cone.CFrame = CFrame.new(box.Position + Vector3.new(0, 0, -1.6)) * CFrame.Angles(0, math.rad(90), 0)
	cone.Parent = model
	model.PrimaryPart = box
	model.Parent = folder
	return model
end

-- 音の波：半径内の使いにダメージを与えて押し返す
local function pulse(owner: Player, speaker: Model)
	local stats = Config.Weapons.speaker
	local center = speaker:GetPivot().Position
	showRing(center)
	local damage = stats.damage * Weapons.getDamageMultiplier(owner, "speaker")
	for _, messenger in MessengerService.getAlive() do
		local offset = messenger.root.Position - center
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= stats.radius then
			local isRepelled = MessengerService.damage(messenger, damage, owner)
			if not isRepelled then
				MessengerService.pushBack(messenger, stats.pushBack)
			end
		end
	end
end

local function onActivated(player: Player)
	if PhaseService:getPhase() ~= "night" then
		Notice.send(player, "スピーカーは夜のあいだだけ置ける！")
		return
	end
	local now = os.clock()
	if now - (lastPlaced[player] or 0) < 1 then
		return
	end
	lastPlaced[player] = now
	local root = Weapons.getRoot(player)
	if root == nil then
		return
	end
	removeSpeaker(player)
	local front = root.Position + root.CFrame.LookVector * 4
	local speaker = buildSpeakerModel(Vector3.new(front.X, 0, front.Z))
	speakers[player] = speaker
	task.spawn(function()
		while speakers[player] == speaker and speaker.Parent do
			pulse(player, speaker)
			task.wait(Config.Weapons.speaker.cooldown)
		end
	end)
end

local function buildTool(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "スピーカー（夜に置く）"
	tool.CanBeDropped = false

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 1.2, 1)
	handle.Color = Color3.fromRGB(58, 47, 107)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool
	Weapons.addPart(tool, handle, "Ring", Vector3.new(0.9, 0.9, 0.1), RING_COLORS[1], CFrame.new(0, 0, -0.55))

	tool.Activated:Connect(function()
		onActivated(player)
	end)
	return tool
end

function SpeakerService:Init()
	folder = Instance.new("Folder")
	folder.Name = "Speakers"
	folder.Parent = workspace
end

function SpeakerService:Start()
	-- ショップで買った人だけに配る
	Weapons.giveOnSpawn(TOOL_NAME, buildTool, function(player: Player)
		return Weapons.owns(player, "speaker")
	end)
	PhaseService.phaseChanged:Connect(function(phase: string)
		if phase ~= "night" then
			for player in table.clone(speakers) do
				removeSpeaker(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		removeSpeaker(player)
		lastPlaced[player] = nil
	end)
end

return SpeakerService
