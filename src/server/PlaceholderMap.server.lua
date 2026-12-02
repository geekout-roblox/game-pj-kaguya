-- 仮のマップ（PR①の確認用）。本物のマップを置いたら、このスクリプトは消す
-- Workspace に "Map" がすでにあれば何もしない
if workspace:FindFirstChild("Map") then
	return
end

local Lighting = game:GetService("Lighting")

local map = Instance.new("Folder")
map.Name = "Map"
map.Parent = workspace

local function part(name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = map
	return p
end

-- 地面（街）
part("map_town_01", Vector3.new(220, 1, 220), Vector3.new(0, 0, 0), Color3.fromRGB(70, 60, 110))

-- ステージ（奥）と集光器
part("map_stage_01", Vector3.new(40, 4, 20), Vector3.new(0, 2.5, -80), Color3.fromRGB(58, 47, 128))
local collector = part("Collector", Vector3.new(6, 8, 6), Vector3.new(0, 8.5, -80), Color3.fromRGB(95, 227, 255), Enum.Material.Neon)
collector.Shape = Enum.PartType.Cylinder
collector.Orientation = Vector3.new(0, 0, 90)

-- 月の使いの通り道（3本・奥から手前へ伸びる目印）
for i, x in { -60, 0, 60 } do
	local lane = part("Lane" .. i, Vector3.new(8, 0.2, 140), Vector3.new(x, 0.6, -10), Color3.fromRGB(200, 200, 230))
	lane.Transparency = 0.6
	lane.CanCollide = false
end

-- 光の湧き場所（8か所の目印）
for i = 1, 8 do
	local angle = (i / 8) * math.pi * 2
	local marker = part("LightSpawn" .. i, Vector3.new(3, 0.2, 3), Vector3.new(math.cos(angle) * 70, 0.6, 30 + math.sin(angle) * 50), Color3.fromRGB(255, 122, 200), Enum.Material.Neon)
	marker.CanCollide = false
end

-- スポーン地点
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.Size = Vector3.new(8, 1, 8)
spawn.Position = Vector3.new(0, 1, 60)
spawn.Parent = map

-- 昼と夜で空の明るさを変える（確認しやすくするため）
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
ReplicatedStorage:GetAttributeChangedSignal("Phase"):Connect(applyLighting)
applyLighting()
