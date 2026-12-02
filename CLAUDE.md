# 開発AIのルール（PJ-KAGUYA）

## 作業の前に読むもの
1. Notion「PJ-KAGUYA 試作の指示書 v1」 https://app.notion.com/p/42a68185fa0781238e04ce9d015d21a6
2. Notion「PJ-KAGUYA GDD（試作版）」 https://app.notion.com/p/42a68185fa0781f7a9f9e92c6070dbb3
3. このリポジトリの README.md と docs/PR_PLAN.md

指示書と GDD が食い違うときは GDD が優先。

## 守ること
- 数値（時間・敵の数・価格など）はコードに直接書かず、`src/shared/Config.lua` から読む
- サーバーが正（判定・通貨・購入の付与はサーバー側。クライアントの申告を信用しない）
- 課金は `MarketplaceService.ProcessReceipt` で購入を記録してから付与する。二重付与・付与漏れを防ぐ
- 倒した月の使いは「キラキラ消えて月へ帰る」演出。血・倒れる表現は使わない
- 1プルリクエスト＝docs/PR_PLAN.md の1段階。説明に「やったこと／確認方法／流用したPJ-ALPHAのコード」を書く

## やってはいけないこと
- 企画を自分で変える（変えたいときは Notion「🔀 企画変更ログ」に提案）
- 本番の課金商品の作成・価格設定・公開設定の変更（人が行う。開発中はテスト用商品）
- 作品名・キャラ名・ロゴ、公式キャラに似せた素材、公式楽曲の使用
- API キーや認証情報をコード・コミット・Slack に書く

## 命名
- アセット：`map_town_01`、`enemy_messenger_small` など GDD「6. アセット一覧」に従う
- 分析イベント：snake_case（GDD「7. 分析イベント一覧」）
