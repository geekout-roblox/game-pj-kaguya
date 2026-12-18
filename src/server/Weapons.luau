--!strict
-- 武器の共通処理：ダメージの倍率（ライブの光・強化Lv）、道具（Tool）の作り方と配り方。
-- 各武器のサービス（NeonSwordService / BubbleGunService / SpeakerService）から使う。
-- 持っている武器と強化Lvは、ProgressService がプレイヤーの属性 WeaponLv_<武器> に書く（0 = 持っていない）。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Weapons = {}

-- 道具の名前（weapon_neon_sword など）→ 渡す処理。買った直後に渡すときに使う
local givers: { [string]: (Player) -> () } = {}

function Weapons.toolName(weaponKey: string): string
	return `weapon_{weaponKey}`
end

-- 強化Lv（0 = 持っていない）
function Weapons.getLevel(player: Player, weaponKey: string): number
	return (player:GetAttribute(`WeaponLv_{weaponKey}`) :: number?) or 0
end

-- 持っているか（Studio で Config.Debug.GiveAllWeapons のときは全員持つ）
function Weapons.owns(player: Player, weaponKey: string): boolean
	if RunService:IsStudio() and Config.Debug.GiveAllWeapons then
		return true
	end
	return Weapons.getLevel(player, weaponKey) > 0
end

-- ライブの光（CheerLightService が夜の始まりに決める）と強化Lvの分だけ強くなる
function Weapons.getDamageMultiplier(player: Player?, weaponKey: string?): number
	local buff = (ReplicatedStorage:GetAttribute("LightBuff") :: number?) or 0
	local level = if player and weaponKey then math.max(1, Weapons.getLevel(player, weaponKey)) else 1
	return (1 + buff) * (1 + Config.UpgradeDamageStep * (level - 1))
end

-- 今すぐ道具を渡す（買った直後・データを読み込んだ直後）
function Weapons.giveNow(player: Player, weaponKey: string)
	local give = givers[Weapons.toolName(weaponKey)]
	if give then
		give(player)
	end
end

-- 光る部品を道具の Handle に溶接してつける
function Weapons.addPart(tool: Tool, handle: BasePart, name: string, size: Vector3, color: Color3, offset: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.CanCollide = false
	part.Massless = true
	part.CFrame = handle.CFrame * offset
	part.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
	return part
end

-- スポーンのたびに道具を Backpack に入れる（持っていなければ）
function Weapons.giveOnSpawn(toolName: string, build: (Player) -> Tool, canHave: ((Player) -> boolean)?)
	local function give(player: Player)
		if canHave and not canHave(player) then
			return
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack == nil or backpack:FindFirstChild(toolName) then
			return
		end
		local character = player.Character
		if character and character:FindFirstChild(toolName) then
			return
		end
		build(player).Parent = backpack
	end
	givers[toolName] = give
	local function setUp(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(give, player)
		end)
		if player.Character then
			give(player)
		end
	end
	Players.PlayerAdded:Connect(setUp)
	for _, player in Players:GetPlayers() do
		setUp(player)
	end
end

-- 足元の位置と向き（HumanoidRootPart がなければ nil）
function Weapons.getRoot(player: Player): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

return Weapons
