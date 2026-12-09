--!strict
-- プレイヤーデータの読み込み・保存（他タイトルでも使える形。タイトルの中身には依存しない）。
-- CONTRIBUTING.md「データ保存・課金・分析イベント送信は、他タイトルでも使える形でモジュール化する」。
--
-- 使い方：
--   local store = PlayerData.new({ name = "PlayerData_v1", version = 1, default = function() return {...} end })
--   store.onLoaded:Connect(function(player, data) ... end)
--   store.start()                       -- 入室・退室・自動保存・サーバー終了時の保存をつなぐ
--   store.update(player, function(data) data.coins += 10 end)
--
-- 守っていること：
--   - DataStore の読み書きは pcall で囲み、間を空けて再試行する
--   - 読み込みに失敗したプレイヤーのデータは保存しない（空のデータで本物を上書きしないため）
--   - データの形を変えたら version を上げ、migrate で古い形から変換する
--   - 退室・サーバー終了（BindToClose）・一定間隔で保存する
-- まだやっていないこと（本番前に検討）：同じプレイヤーが別サーバーに同時にいるときのロック

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type Options = {
	name: string, -- DataStore の名前
	version: number, -- データの形の版
	default: () -> { [string]: any },
	migrate: ((data: { [string]: any }, fromVersion: number) -> { [string]: any })?,
	autosaveSeconds: number?,
	retries: number?,
}

type Entry = {
	data: { [string]: any },
	canSave: boolean, -- 読み込みに失敗したときは false（保存しない）
	isDirty: boolean,
}

local PlayerData = {}

local RECEIPT_HISTORY = 100 -- 覚えておく課金の処理済みIDの数

local function withRetry<T>(retries: number, action: () -> T): (boolean, T?)
	local lastError: any = nil
	for attempt = 1, retries do
		local ok, result = pcall(action)
		if ok then
			return true, result
		end
		lastError = result
		task.wait(attempt)
	end
	warn(`[PlayerData] DataStore の処理に失敗しました: {lastError}`)
	return false, nil
end

function PlayerData.new(options: Options)
	local retries = options.retries or 3
	local loadedEvent = Instance.new("BindableEvent")
	local entries: { [Player]: Entry } = {}

	local ok, storeOrError = pcall(function()
		return DataStoreService:GetDataStore(options.name)
	end)
	local dataStore: DataStore? = if ok then storeOrError :: DataStore else nil
	if not ok then
		warn(
			`[PlayerData] DataStore を開けません（Studio では「APIサービスへのアクセス」を有効にする）: {storeOrError}`
		)
	end

	local store = {}
	-- (player: Player, data: { [string]: any }) で発火する
	store.onLoaded = loadedEvent.Event

	local function keyOf(player: Player): string
		return `player_{player.UserId}`
	end

	local function migrate(data: { [string]: any }): { [string]: any }
		local fromVersion = (data.version :: number?) or 0
		if fromVersion < options.version and options.migrate then
			data = options.migrate(data, fromVersion)
		end
		-- 足りない項目は初期値で埋める（項目を追加したときのため）
		for key, value in options.default() do
			if data[key] == nil then
				data[key] = value
			end
		end
		data.version = options.version
		return data
	end

	local function load(player: Player)
		local data: { [string]: any }? = nil
		local canSave = false
		if dataStore then
			local isLoaded, result = withRetry(retries, function()
				return (dataStore :: DataStore):GetAsync(keyOf(player))
			end)
			if isLoaded then
				canSave = true
				data = if typeof(result) == "table" then result :: any else nil
			end
		end
		if player.Parent == nil then
			return
		end
		local entry: Entry = {
			data = migrate(data or options.default()),
			canSave = canSave,
			isDirty = false,
		}
		entries[player] = entry
		loadedEvent:Fire(player, entry.data)
	end

	local function save(player: Player): boolean
		local entry = entries[player]
		if entry == nil or not entry.canSave or dataStore == nil then
			return false
		end
		if not entry.isDirty then
			return true
		end
		local snapshot = table.clone(entry.data)
		local isSaved = withRetry(retries, function()
			return (dataStore :: DataStore):UpdateAsync(keyOf(player), function()
				return snapshot
			end)
		end)
		if isSaved then
			entry.isDirty = false
		end
		return isSaved
	end

	-- 読み込み済みのデータ（読み込み前は nil）
	function store.get(player: Player): { [string]: any }?
		local entry = entries[player]
		return if entry then entry.data else nil
	end

	-- データを書き換える。読み込み前なら false
	function store.update(player: Player, change: ({ [string]: any }) -> ()): boolean
		local entry = entries[player]
		if entry == nil then
			return false
		end
		change(entry.data)
		entry.isDirty = true
		return true
	end

	-- 読み込みに失敗して、保存できない状態か
	function store.isSaveDisabled(player: Player): boolean
		local entry = entries[player]
		return entry ~= nil and not entry.canSave
	end

	function store.saveNow(player: Player): boolean
		return save(player)
	end

	-- 課金の付与（ProcessReceipt 用）。同じ receiptId は二度付与しない。
	-- 付与と「処理済みの記録」を同じデータに入れて保存する。戻り値：
	--   "granted" … 付与して保存できた（または前に付与済み）→ PurchaseGranted を返してよい
	--   "pending" … まだ付与できない／保存できなかった → NotProcessedYet を返す（Roblox があとで再送する）
	function store.grantOnce(player: Player, receiptId: string, change: ({ [string]: any }) -> ()): string
		local entry = entries[player]
		if entry == nil or not entry.canSave then
			return "pending"
		end
		local receipts = entry.data.receipts
		if typeof(receipts) ~= "table" then
			receipts = {}
			entry.data.receipts = receipts
		end
		if table.find(receipts, receiptId) == nil then
			change(entry.data)
			table.insert(receipts, receiptId)
			-- 古い記録は消す（Roblox の再送はふつう短い期間なので、新しい分だけ残せば足りる）
			while #receipts > RECEIPT_HISTORY do
				table.remove(receipts, 1)
			end
			entry.isDirty = true
		end
		-- 保存できなくても、メモリ上は付与済みなので再送されても二重にはならない
		return if save(player) then "granted" else "pending"
	end

	function store.start()
		Players.PlayerAdded:Connect(load)
		for _, player in Players:GetPlayers() do
			task.spawn(load, player)
		end
		Players.PlayerRemoving:Connect(function(player: Player)
			save(player)
			entries[player] = nil
		end)
		game:BindToClose(function()
			local pending = 0
			for player in entries do
				pending += 1
				task.spawn(function()
					save(player)
					pending -= 1
				end)
			end
			local deadline = os.clock() + 25
			while pending > 0 and os.clock() < deadline do
				task.wait(0.2)
			end
		end)
		task.spawn(function()
			while true do
				task.wait(options.autosaveSeconds or 60)
				for player in entries do
					task.spawn(save, player)
				end
			end
		end)
	end

	return store
end

return PlayerData
