-- PJ-KAGUYA 設定ファイル（数値はすべて仮。テストプレイで調整する）
-- 出典：Notion「PJ-KAGUYA GDD（試作版）」v0.2

local Config = {}

Config.MaxPlayers = 4

-- 1日の長さ（秒）
Config.Phase = {
	DayDuration = 120,
	NightDuration = 150,
	MorningDuration = 30,
}

-- 動作確認を早くするための設定。Studio で遊ぶときだけ有効（公開サーバーでは無視される）
Config.Debug = {
	FastPhases = true, -- true の間は下の短い時間で回す
	FastDay = 15,
	FastNight = 15,
	FastMorning = 5,
}

-- 応援の光
Config.Light = {
	SpawnPointCount = 8,
	SpawnInterval = 3, -- 秒ごとに1つ湧く（湧き場所ごと）
	CarryLimit = 5,
	CarryLimitPassBonus = 2, -- ゲームパス「光を運ぶ量＋2」
	BuffPer = 100, -- 光100個ごとに
	BuffStep = 0.10, -- 全員の攻撃力 +10%
	BuffMax = 0.50, -- 最大 +50%
}

-- ライブゲージ
Config.LiveGauge = {
	Max = 100,
	Damage = { small = 5, lantern = 15, boss = 40 },
	SabiMax = 100,
	SabiPerRepel = { small = 4, lantern = 10, boss = 0 },
}

-- 月の使い
Config.Messenger = {
	Types = {
		small = { health = 30, speed = 8 },
		lantern = { health = 120, speed = 5 },
		boss = { health = 2000, speed = 3 },
	},
	LaneCount = 3,
	BossEveryNights = 7,
	BossHealthGrowth = 0.5, -- 満月ボスは回ごとに体力 +50%
	-- 人数補正（少ないときに敵を減らす）
	PlayerScale = { [1] = 0.5, [2] = 0.7, [3] = 0.85, [4] = 1.0 },
	SpeedCap = 2.0,
}

-- 1〜7夜の表（それ以降は計算式）
Config.NightTable = {
	[1] = { fujyu = 50, small = 10, lantern = 0, speedMul = 1.0 },
	[2] = { fujyu = 70, small = 14, lantern = 0, speedMul = 1.0 },
	[3] = { fujyu = 90, small = 18, lantern = 0, speedMul = 1.1 },
	[4] = { fujyu = 120, small = 20, lantern = 2, speedMul = 1.1 },
	[5] = { fujyu = 150, small = 22, lantern = 4, speedMul = 1.2 },
	[6] = { fujyu = 180, small = 24, lantern = 6, speedMul = 1.2 },
	[7] = { fujyu = 300, small = 30, lantern = 0, speedMul = 1.3 },
}

-- 8夜目以降：前の夜の報酬 ×1.08、敵 +3、速さは上限まで少しずつ
Config.EndlessGrowth = {
	FujyuMul = 1.08,
	AddEnemies = 3,
	SpeedStep = 0.03,
	LanternShare = 0.25, -- 増えた敵のうち提灯持ちの割合
}

Config.ContributionBonusMax = 0.5 -- 貢献ボーナス最大 +50%
Config.MilestoneNights = { 10, 25, 50, 100 }

-- 武器
Config.Weapons = {
	neon_sword = { price = 0, damage = 15, cooldown = 0.4, range = 8 },
	bubble_gun = { price = 150, damage = 6, cooldown = 0.15, range = 60, usesLight = true },
	speaker = { price = 250, damage = 4, cooldown = 1.0, radius = 14, perPlayer = 1 },
}
Config.UpgradePrices = { 100, 200, 350, 500 } -- Lv2〜Lv5
Config.UpgradeDamageStep = 0.2

Config.StageUpgrades = {
	live_gauge_max = { price = 200, bonus = 0.2 },
	collector_capacity = { price = 150, bonus = 0.2 },
}

-- 課金（IDは人が作成後に入れる。0のあいだは無効）
Config.Monetization = {
	GamePasses = {
		fujyu_x2 = { id = 0, robux = 199 },
		carry_plus2 = { id = 0, robux = 99 },
		moonlight_neon_sword = { id = 0, robux = 299 },
	},
	DevProducts = {
		fujyu_pack_s = { id = 0, robux = 25, amount = 100 },
		fujyu_pack_m = { id = 0, robux = 99, amount = 450 },
		fujyu_pack_l = { id = 0, robux = 399, amount = 2000 },
		revive = { id = 0, robux = 49, gaugeRestore = 0.5, perRun = 1 },
		sabi_now = { id = 0, robux = 29 },
	},
}

return Config
