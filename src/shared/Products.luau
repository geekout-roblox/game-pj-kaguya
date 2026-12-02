--!strict
-- ゲームパス・デベロッパープロダクトのID（Creator Hub で人が作成してから入れる）。
-- ID が 0 のあいだは無効として扱う。価格は Creator Hub 側が正（ここは目安の記録）。

local Products = {
	GamePasses = {
		FUJYU_X2 = { id = 0, robux = 199 }, -- ふじゅ～2倍
		CARRY_PLUS2 = { id = 0, robux = 99 }, -- 光を運ぶ量＋2
		MOONLIGHT_NEON_SWORD = { id = 0, robux = 299 }, -- 月光級のネオンソード
	},
	DevProducts = {
		FUJYU_PACK_S = { id = 0, robux = 25, amount = 100 },
		FUJYU_PACK_M = { id = 0, robux = 99, amount = 450 },
		FUJYU_PACK_L = { id = 0, robux = 399, amount = 2000 },
		REVIVE = { id = 0, robux = 49 }, -- 復活（ライブゲージ半分でその夜から。同じ回に1回まで）
		SABI_NOW = { id = 0, robux = 29 }, -- サビすぐ発動（全員に効果）
	},
}

return Products
