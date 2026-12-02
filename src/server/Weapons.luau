--!strict
-- 武器の共通処理：ダメージの倍率（ライブの光）、道具（Tool）の作り方と配り方。
-- 各武器のサービス（NeonSwordService / BubbleGunService / SpeakerService）から使う。

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Weapons = {}

-- ライブの光（CheerLightService が夜の始まりに決める）の分だけ強くなる
function Weapons.getDamageMultiplier(): number
	local buff = (ReplicatedStorage:GetAttribute("LightBuff") :: number?) or 0
	return 1 + buff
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
