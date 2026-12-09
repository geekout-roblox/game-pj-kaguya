--!strict
-- 仮のマップ（確認用）。本物のマップを world/ に置いたら、このファイルは消す。
-- Workspace に "Map" がすでにあれば何もしない。
-- 他のサービスは Workspace.Map の中の名前（map_stage_01 / Collector / CollectorZone / LightSpawn1〜8 /
-- ShopStall / RankingBoard）で場所を見つける。

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local PlaceholderMapService = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

local function applyLighting()
	local phase = ReplicatedStorage:GetAttribute("Phase")
	if phase == "night" then
		Lighting.ClockTime = 0
	elseif phase == "morning" then
		Lighting.ClockTime = 6.5
	else
		Lighting.ClockTime = 14
	end
end

function PlaceholderMapService:Init()
	if workspace:FindFirstChild("Map") then
		return
	end

	local map = Instance.new("Folder")
	map.Name = "Map"

	makePart(map, "map_town_01", Vector3.new(220, 1, 220), Vector3.new(0, -0.5, 0), Color3.fromRGB(70, 60, 110))
	makePart(map, "map_stage_01", Vector3.new(40, 4, 20), Vector3.new(0, 2, -80), Color3.fromRGB(58, 47, 128))

	local collector = makePart(
		map,
		"Collector",
		Vector3.new(8, 6, 6),
		Vector3.new(0, 7, -80),
		Color3.fromRGB(95, 227, 255),
		Enum.Material.Neon
	)
	collector.Shape = Enum.PartType.Cylinder
	collector.Orientation = Vector3.new(0, 0, 90)

	-- 集光器の手前の受付エリア（光る床）。ここに乗れば、ステージに上がらなくても光を納められる
	local zone = makePart(
		map,
		"CollectorZone",
		Vector3.new(16, 0.4, 8),
		Vector3.new(0, 0.2, -57),
		Color3.fromRGB(95, 227, 255),
		Enum.Material.Neon
	)
	zone.Transparency = 0.3

	-- ステージへの階段（3段）
	for step = 1, 3 do
		makePart(
			map,
			`StageStep{step}`,
			Vector3.new(12, step * 1.3, 2),
			Vector3.new(0, step * 0.65, -70 + (3 - step) * 2 + 2),
			Color3.fromRGB(74, 61, 153)
		)
	end

	-- ステージ横の屋台（乗るとショップが開く）
	local stall = makePart(
		map,
		"ShopStall",
		Vector3.new(10, 0.4, 10),
		Vector3.new(30, 0.2, -62),
		Color3.fromRGB(255, 211, 107),
		Enum.Material.Neon
	)
	stall.Transparency = 0.3
	local roof =
		makePart(map, "ShopStallRoof", Vector3.new(12, 1, 12), Vector3.new(30, 9, -62), Color3.fromRGB(255, 122, 200))
	roof.CanCollide = false

	-- ステージ横のランキング板（文字は RankingService が出す）
	makePart(map, "RankingBoard", Vector3.new(16, 12, 1), Vector3.new(-30, 7, -62), Color3.fromRGB(30, 22, 70))

	for index = 1, Config.Light.SpawnPointCount do
		local angle = (index / Config.Light.SpawnPointCount) * math.pi * 2
		local marker = makePart(
			map,
			`LightSpawn{index}`,
			Vector3.new(3, 0.2, 3),
			Vector3.new(math.cos(angle) * 70, 0.1, 30 + math.sin(angle) * 50),
			Color3.fromRGB(255, 122, 200),
			Enum.Material.Neon
		)
		marker.CanCollide = false
	end

	map.Parent = workspace
end

function PlaceholderMapService:Start()
	ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(applyLighting)
	applyLighting()
end

return PlaceholderMapService
