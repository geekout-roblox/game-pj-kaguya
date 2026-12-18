--!strict
-- RemoteEvent（サーバーとクライアントの連絡線）の名前と取り出し方。
-- 置き場所は ReplicatedStorage.Remotes。作るのはサーバー、クライアントはできるまで待つ。
-- （PJ-ALPHA の Remotes.luau を流用）

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {
	-- サーバー → クライアント
	PHASE_CHANGED = "PhaseChanged", -- 昼・夜・朝が変わった（段階・何夜目・終わる時刻）
	RUN_FAILED = "RunFailed", -- ライブゲージが0になった（到達した夜, 復活を待っているか）。false なら1夜目に戻った
	SHOW_NOTICE = "ShowNotice", -- 画面にお知らせを出す（文字）
	OPEN_SHOP = "OpenShop", -- 屋台に乗ったのでショップを開く
	-- クライアント → サーバー
	REQUEST_PURCHASE = "RequestPurchase", -- ショップで買う（種類, 品目）。サーバーで値段・持ち物を確かめる
}

local function getFolder(): Instance
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if folder == nil then
			local newFolder = Instance.new("Folder")
			newFolder.Name = FOLDER_NAME
			newFolder.Parent = ReplicatedStorage
			return newFolder
		end
		return folder
	end
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

-- 名前から RemoteEvent を取り出す。サーバーでは、なければ作る
function Remotes.getEvent(name: string): RemoteEvent
	local folder = getFolder()
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name)
		if existing and existing:IsA("RemoteEvent") then
			return existing
		end
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		return event
	end
	return folder:WaitForChild(name) :: RemoteEvent
end

return Remotes
