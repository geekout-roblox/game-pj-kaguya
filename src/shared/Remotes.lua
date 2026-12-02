-- サーバーとクライアントの通信（RemoteEvent）をまとめて用意する
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"PhaseChanged", -- (phase, nightNumber, endsAt)
	"RunFailed", -- (reachedNight)
}

local folder = ReplicatedStorage:FindFirstChild("Remotes")
if RunService:IsServer() and not folder then
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	for _, name in NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
elseif not folder then
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

local Remotes = {}
for _, name in NAMES do
	Remotes[name] = folder:WaitForChild(name)
end
return Remotes
