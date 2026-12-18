--!strict
-- ネオンソード（試作の指示書 v1「⑥武器3つ」の初期装備／ docs/PR_PLAN.md ③）。
-- 全員がスポーン時にネオンソード（Tool）を持つ。タップ・クリックで振ると、前方の近くにいる月の使いに当たる。
-- 当たり判定・ダメージはサーバーで行う（Tool.Activated はサーバーでも受け取れるので RemoteEvent は使わない）。
-- ダメージ = Config.Weapons.neon_sword.damage ×（1 + ライブの光）×（強化Lvの倍率）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Weapons = require(script.Parent.Parent.Weapons)
local MessengerService = require(script.Parent.MessengerService)

local TOOL_NAME = "weapon_neon_sword"
local BLADE_COLORS = { Color3.fromRGB(255, 122, 200), Color3.fromRGB(95, 227, 255) }

local NeonSwordService = {}

local lastSwing: { [Player]: number } = {}

local function getDamage(player: Player): number
	return Config.Weapons.neon_sword.damage * Weapons.getDamageMultiplier(player, "neon_sword")
end

-- 振ったときの光の弧（見た目だけ）
local function showSlash(rootPart: BasePart)
	local slash = Instance.new("Part")
	slash.Name = "Slash"
	slash.Anchored = true
	slash.CanCollide = false
	slash.CanTouch = false
	slash.CanQuery = false
	slash.Material = Enum.Material.Neon
	slash.Color = BLADE_COLORS[math.random(1, #BLADE_COLORS)]
	slash.Size = Vector3.new(Config.Weapons.neon_sword.range * 1.6, 0.3, Config.Weapons.neon_sword.range * 0.8)
	slash.CFrame = rootPart.CFrame * CFrame.new(0, 0.5, -Config.Weapons.neon_sword.range * 0.5)
	slash.Transparency = 0.2
	slash.Parent = workspace
	local tween = TweenService:Create(slash, TweenInfo.new(0.2), { Transparency = 1 })
	tween:Play()
	tween.Completed:Connect(function()
		slash:Destroy()
	end)
end

local function onActivated(player: Player)
	local now = os.clock()
	if now - (lastSwing[player] or 0) < Config.Weapons.neon_sword.cooldown then
		return
	end
	lastSwing[player] = now

	local character = player.Character
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if rootPart == nil or not rootPart:IsA("BasePart") then
		return
	end
	showSlash(rootPart)

	local origin = rootPart.Position
	local forward = rootPart.CFrame.LookVector
	local range = Config.Weapons.neon_sword.range
	local damage = getDamage(player)
	for _, messenger in MessengerService.getAlive() do
		local offset = messenger.root.Position - origin
		local flat = Vector3.new(offset.X, 0, offset.Z)
		local distance = flat.Magnitude
		-- 大きい使い（提灯持ち・満月ボス）は体の大きさの分だけ遠くからでも当たる
		local reach = range + 1.5 * ((Config.Messenger.Types[messenger.kind].scale or 1) - 1)
		if distance <= reach and (distance < 1 or flat.Unit:Dot(forward) >= Config.Weapons.neon_sword.frontDot) then
			MessengerService.damage(messenger, damage, player)
		end
	end
end

local function buildTool(player: Player): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.ToolTip = "ネオンソード"
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, -1.6, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 4, 0.4)
	handle.Material = Enum.Material.Neon
	handle.Color = BLADE_COLORS[1]
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local guard = Instance.new("Part")
	guard.Name = "Guard"
	guard.Size = Vector3.new(1.2, 0.3, 0.6)
	guard.Color = Color3.fromRGB(255, 211, 107)
	guard.CanCollide = false
	guard.Massless = true
	guard.Parent = tool
	local weld = Instance.new("WeldConstraint")
	guard.CFrame = handle.CFrame * CFrame.new(0, -1.6, 0)
	weld.Part0 = handle
	weld.Part1 = guard
	weld.Parent = guard

	tool.Activated:Connect(function()
		onActivated(player)
	end)
	return tool
end

local function giveSword(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack == nil or backpack:FindFirstChild(TOOL_NAME) then
		return
	end
	local character = player.Character
	if character and character:FindFirstChild(TOOL_NAME) then
		return
	end
	buildTool(player).Parent = backpack
end

local function setUpPlayer(player: Player)
	player.CharacterAdded:Connect(function()
		task.defer(giveSword, player)
	end)
	if player.Character then
		giveSword(player)
	end
end

function NeonSwordService:Start()
	Players.PlayerAdded:Connect(setUpPlayer)
	for _, player in Players:GetPlayers() do
		setUpPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		lastSwing[player] = nil
	end)
end

return NeonSwordService
