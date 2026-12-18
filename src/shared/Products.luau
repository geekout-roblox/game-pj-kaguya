--!strict
-- ゲームパス・デベロッパープロダクトのID（Creator Hub で人が作成してから入れる）。
-- ID が 0 のあいだは無効として扱う（ショップは「準備中」、復活の待ち時間も出ない）。
-- 価格は Creator Hub 側が正（ここは目安の記録）。開発中は開発用エクスペリエンスに作ったテスト用の商品のIDを入れる。

local Products = {
	GamePasses = {
		FUJYU_X2 = { id = 0, robux = 199, name = "ふじゅ～2倍", detail = "夜の報酬がずっと2倍" },
		CARRY_PLUS2 = { id = 0, robux = 99, name = "光を運ぶ量＋2", detail = "一度に運べる光が増える" },
		MOONLIGHT_NEON_SWORD = {
			id = 0,
			robux = 299,
			name = "月光級のネオンソード",
			detail = "見た目違い＋少し強いネオンソード",
		},
	},
	DevProducts = {
		FUJYU_PACK_S = {
			id = 0,
			robux = 25,
			amount = 100,
			name = "ふじゅ～パック 小",
			detail = "ふじゅ～ 100",
		},
		FUJYU_PACK_M = {
			id = 0,
			robux = 99,
			amount = 450,
			name = "ふじゅ～パック 中",
			detail = "ふじゅ～ 450",
		},
		FUJYU_PACK_L = {
			id = 0,
			robux = 399,
			amount = 2000,
			name = "ふじゅ～パック 大",
			detail = "ふじゅ～ 2000",
		},
		-- 復活（ライブゲージ半分でその夜から。同じ回に1回まで）。ゲームオーバー画面から買う
		REVIVE = { id = 0, robux = 49, name = "復活", detail = "ライブゲージ半分でその夜をやり直す" },
		SABI_NOW = {
			id = 0,
			robux = 29,
			name = "サビすぐ発動",
			detail = "大技をすぐ使う（全員に効果）",
		},
	},
	-- ショップの「課金」タブに並べる順（REVIVE はゲームオーバー画面だけ）
	ShopOrder = {
		{ kind = "pass", key = "FUJYU_X2" },
		{ kind = "pass", key = "CARRY_PLUS2" },
		{ kind = "pass", key = "MOONLIGHT_NEON_SWORD" },
		{ kind = "product", key = "FUJYU_PACK_S" },
		{ kind = "product", key = "FUJYU_PACK_M" },
		{ kind = "product", key = "FUJYU_PACK_L" },
		{ kind = "product", key = "SABI_NOW" },
	},
}

return Products
