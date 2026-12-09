--!strict
-- バブルガン（試作の指示書 v1「⑥武器3つ」の遠距離武器）。
-- 振る（タップ・クリック）と、向いている方向のいちばん近い月の使いに泡を飛ばす。
-- 持っている光を1個使って撃つ。光がないときは弱い泡（Config.Weapons.bubble_gun.noLightMul）。
-- 狙い・当たり・ダメージはすべてサーバーで決める（Tool.Activated をサーバーで受ける）。
-- ショップで買った人がスポーン時に持つ（強化Lvで攻撃力が上がる）。

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Weapons = require(script.Parent.Parent.Weapons)
local MessengerService = require(script.Parent.MessengerService)

local TOOL_NAME = "weapon_bubble_gun"
local BUBBLE_COLORS = { Color3.fromRGB(180, 240, 255), Color3.fromRGB(255, 190, 230), Color3.fromRGB(255, 236, 170) }

local BubbleGunService = {}

local lastShot: { [Player]: number } = {}

-- 向いている方向（aimDot 以内）で射程内のいちばん近い使い
local function findTarget(root: BasePart): MessengerService.Messenger?
	local stats = Config.Weapons.bubble_gun
	local origin = root.Position
	local forward = root.CFrame.LookVector
	local best: MessengerService.Messenger? = nil
	local bestDistance = math.huge
	for _, messenger in MessengerService.getAlive() do
		local offset = messenger.root.Position - origin
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local distance = flat.Magnitude
		if distance <= stats.range and distance > 0.5 and flat.Unit:Dot(forward) >= stats.aimDot then
			if distance < bestDistance then
				best = messenger
				bestDistance = distance
			end
		end
	end
	return best
end

local function flyBubble(from: Vector3, to: Vector3, isStrong: boolean): number
	local bubble = Instance.new("Part")
	bubble.Name = "Bubble"
	bubble.Shape = Enum.PartType.Ball
	bubble.Anchored = true
	bubble.CanCollide = false
	bubble.CanTouch = false
	bubble.CanQuery = false
	bubble.Material = Enum.Material.Glass
	bubble.Color = BUBBLE_COLORS[math.random(1, #BUBBLE_COLORS)]
	local size = if isStrong then 1.6 else 1
	bubble.Size = Vector3.new(size, size, size)
	bubble.Transparency = 0.3
	bubble.Position = from
	bubble.Parent = workspace
	local travelTime = (to - from).Magnitude / Config.Weapons.bubble_gun.bubbleSpeed
	local tween = TweenService:Create(bubble, TweenInfo.new(travelTime, Enum.EasingStyle.Linear), { Position = to })
	tween:Play()
	tween.Completed:Connect(function()
		bubble:Destroy()
	end)
	return travelTime
end

local function onActivated(player: Player)
	local stats = Config.Weapons.bubble_gun
	local now = os.clock()
	if now - (lastShot[player] or 0) < stats.cooldown then
		return
	end
	lastShot[player] = now

	local root = Weapons.getRoot(player)
	if root == nil then
		return
	end

	-- 光を1個使えれば強い泡
	local carried = (player:GetAttribute("CarriedLight") :: number?) or 0
	local isStrong = stats.usesLight and carried > 0
	if isStrong then
		player:SetAttribute("CarriedLight", carried - 1)
	end
	local damage = stats.damage
		* Weapons.getDamageMultiplier(player, "bubble_gun")
		* (if isStrong then 1 else stats.noLightMul)

	local from = root.Position + root.CFrame.LookVector * 2 + Vector3.new(0, 1, 0)
	local target = findTarget(root)
	if target == nil then
		flyBubble(from, from + root.CFrame.LookVector * stats.range * 0.5, isStrong)
		return
	end
	local travelTime = flyBubble(from, target.root.Position, isStrong)
	task.delay(travelTime, function()
		MessengerService.damage(target, damage, player)
	end)
end

local function buildTool(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "バブルガン（光を1個使って撃つ）"
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, 0, 0.6)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 0.8, 1.8)
	handle.Color = Color3.fromRGB(255, 190, 230)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local tank = Weapons.addPart(
		tool,
		handle,
		"Tank",
		Vector3.new(0.9, 0.9, 0.9),
		Color3.fromRGB(180, 240, 255),
		CFrame.new(0, 0.7, 0.2)
	)
	tank.Shape = Enum.PartType.Ball
	tank.Material = Enum.Material.Glass
	tank.Transparency = 0.3

	tool.Activated:Connect(function()
		onActivated(player)
	end)
	return tool
end

function BubbleGunService:Start()
	-- ショップで買った人だけに配る
	Weapons.giveOnSpawn(TOOL_NAME, buildTool, function(player: Player)
		return Weapons.owns(player, "bubble_gun")
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
		lastShot[player] = nil
	end)
end

return BubbleGunService
