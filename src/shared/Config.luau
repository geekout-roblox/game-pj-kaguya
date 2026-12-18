--!strict
-- PJ-KAGUYA 設定ファイル（PJ-ALPHA の Constants にあたる）（数値はすべて仮。テストプレイで調整する）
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
	FastNight = 40, -- 月の使いがステージに着くまで見られる長さ
	FastMorning = 5,
	LogAnalyticsErrors = true, -- 分析イベントを送れなかったときに出力に出す
	StartNight = 1, -- 何夜目から始めるか（Studio だけ。例：4 で提灯持ち、7 で満月ボスをすぐ確認できる）
	GiveAllWeapons = false, -- true にすると Studio だけ、買っていなくても全員が3つの武器を持つ
}

-- 乗って使う場所（集光器など）が続けて反応しないための間隔（秒）
Config.PadCooldownSeconds = 0.5

-- 応援の光
Config.Light = {
	-- 光は街（map_town_01）の中のランダムな場所に湧く（ステージのまわりには出さない）
	SpawnInterval = 0.4, -- この秒数ごとに1つ湧く（前の「8か所×3秒ごと」とほぼ同じ量）
	MaxOrbsOnMap = 16, -- 街に同時に浮かぶ光の数の上限
	EdgeMargin = 10, -- 街の端からこの距離より内側に出す
	-- 光を出さない範囲（ステージと集光器のまわり）。x・z の範囲
	NoSpawnArea = { minX = -28, maxX = 28, minZ = -100, maxZ = -48 },
	HintCooldownSeconds = 3, -- 集光器で納められないときの案内を出す間隔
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
	SabiBossDamageRatio = 0.25, -- サビの大技が満月ボスに与えるダメージ（最大体力に対する割合）
}

-- 月の使い
Config.Messenger = {
	Types = {
		small = { health = 30, speed = 8, scale = 1 },
		lantern = { health = 120, speed = 5, scale = 1.4 },
		boss = { health = 2000, speed = 3, scale = 3.5 },
	},
	BossEveryNights = 7,
	BossHealthGrowth = 0.5, -- 満月ボスは回ごとに体力 +50%
	-- 人数補正（少ないときに敵を減らす）
	PlayerScale = { [1] = 0.5, [2] = 0.7, [3] = 0.85, [4] = 1.0 },
	SpeedCap = 2.0,
	SpawnWindowRatio = 0.5, -- 夜の最初のこの割合のあいだに、順番に出てくる
	SpawnRadius = 110, -- ステージの中心からこの距離の円の上のどこかから出てくる
	SpawnArcDegrees = 160, -- 出てくる方向の範囲（街側を中心に左右へ広げた角度）
	StageReachRadius = 14, -- ステージの中心からこの距離まで来たら着いたとみなす
	FloatHeight = 4, -- 地面からの高さ
	VanishSeconds = 0.6, -- 倒したときにキラキラ消えて月へ帰る演出の長さ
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
	-- range：当たる距離。frontDot：前方とみなす範囲（1 に近いほど正面だけ、-0.3 なら左右と少し後ろまで）
	neon_sword = { price = 0, damage = 15, cooldown = 0.4, range = 12, frontDot = -0.3 },
	-- 光を1個使って撃つ。光がないときは弱い泡（damage × noLightMul）
	bubble_gun = {
		price = 150,
		damage = 6,
		cooldown = 0.15,
		range = 60,
		usesLight = true,
		noLightMul = 0.5,
		aimDot = 0.85, -- 正面からどれくらいずれた使いまで狙うか（1 に近いほど正面だけ）
		bubbleSpeed = 90,
	},
	-- 夜のあいだだけ置ける。音の波で近くの使いにダメージを与え、少し押し返す
	speaker = { price = 250, damage = 4, cooldown = 1.0, radius = 14, perPlayer = 1, pushBack = 3 },
}
-- ショップでの表示名と並び順
Config.WeaponOrder = { "neon_sword", "bubble_gun", "speaker" }
Config.WeaponNames = { neon_sword = "ネオンソード", bubble_gun = "バブルガン", speaker = "スピーカー" }
Config.MaxWeaponLevel = 5
Config.UpgradePrices = { 100, 200, 350, 500 } -- Lv2〜Lv5
Config.UpgradeDamageStep = 0.2 -- Lv が1上がるごとに攻撃力 +20%

-- ステージ強化。サーバーに1人でも持っている人がいれば、全員に効く（重ねがけはしない）
Config.StageUpgradeOrder = { "live_gauge_max", "collector_capacity" }
Config.StageUpgrades = {
	-- ライブゲージの最大値 +20%（100 → 120）
	live_gauge_max = { price = 200, bonus = 0.2, name = "ライブゲージ最大値＋20%" },
	-- 集光器の容量 +20%：ライブの光の上限を +20% 広げる（+50% → +60%）。解釈は仮（PRで確認）
	collector_capacity = { price = 150, bonus = 0.2, name = "集光器の容量＋20%" },
}

-- データ保存（DataStore）。データの形を変えたら Version を上げ、変換処理を書く
Config.Save = {
	StoreName = "PlayerData_v1",
	Version = 1,
	AutosaveSeconds = 60,
}

-- ランキング板
Config.Ranking = {
	StoreName = "BestNight_v1", -- 全体ランキング（OrderedDataStore）
	TopCount = 10,
	RefreshSeconds = 60,
}

-- 課金「復活」：負けたあと、この秒数のあいだ復活を買える。買うとライブゲージ半分でその夜をやり直す（同じ回に1回まで）
Config.Revive = {
	WindowSeconds = 10,
	GaugeRatio = 0.5,
}

-- ゲームパス「月光級のネオンソード」：見た目違い＋少し強い
Config.MoonlightSword = { damageMul = 1.15 }

-- ショップ（屋台）
Config.ShopRequestCooldown = 0.3 -- 購入のお願いを受け付ける間隔（秒）

-- 課金商品のIDと価格の目安は Products.luau

return Config
