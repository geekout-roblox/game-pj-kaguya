# game-pj-kaguya（PJ-KAGUYA・仮）

満月ライブ防衛ゲームの試作リポジトリです。開発基盤（構成・CI・自動公開）は PJ-ALPHA と同じです。

> 昼にファンの光を集めて、満月の夜にライブとポップな武器で、月から迎えにくる使いからかぐやを守る。

## まず読むもの

| 資料 | 場所 |
| --- | --- |
| コンセプト共創ページ（企画の全体・画像） | https://app.notion.com/p/42a68185fa0781f09018e996c9593709 |
| GDD（試作版） | https://app.notion.com/p/42a68185fa0781f7a9f9e92c6070dbb3 |
| 試作の指示書 v1（開発AI向け） | https://app.notion.com/p/42a68185fa0781238e04ce9d015d21a6 |
| Claude Code への指示書 | [CLAUDE.md](CLAUDE.md) |
| 開発ルール | [CONTRIBUTING.md](CONTRIBUTING.md) |
| プルリクエストの順番 | [docs/PR_PLAN.md](docs/PR_PLAN.md) |
| 動作確認のしかた | [docs/SETUP.md](docs/SETUP.md) |

記録の正本は Notion です。企画を変えるときは Notion の「🔀 企画変更ログ」に提案してから。

## 遊びの流れ

1. **昼（120秒）**：街に湧く「応援の光」を拾ってステージの集光器へ運ぶ
2. **夜（150秒）**：月の使いが3本の通り道からステージへ。武器で追い返す。ライブゲージが0で負け
3. **朝（30秒）**：ふじゅ～を受け取り、ショップで強化 → 次の夜へ（終わりなし。7夜ごとに満月ボス）

1サーバー最大4人。負けたら1夜目から（ふじゅ～と購入品は残る）。

## 構成

```
game-pj-kaguya/
├─ world/                 … Workspace（地形・モデル。Studioで作ったものは .rbxm で置く）
├─ src/
│  ├─ server/
│  │  ├─ main.server.luau … Services を起動
│  │  └─ Services/        … PhaseService（昼夜）、PlaceholderMapService（仮マップ）…
│  ├─ client/
│  │  ├─ main.client.luau … Controllers を起動
│  │  └─ Controllers/     … HudController …
│  └─ shared/
│     ├─ Loader.luau      … Init → Start の起動処理（PJ-ALPHA と同じ）
│     ├─ Config.luau      … 調整値（数値はすべてここ）
│     ├─ Products.luau    … ゲームパス・商品ID
│     ├─ Assets.luau      … アセットID
│     └─ Remotes.luau     … RemoteEvent の名前
├─ docs/                  … PR_PLAN.md、SETUP.md
├─ .github/               … CI、開発用プレイスへの自動公開、PRテンプレート
└─ rokit.toml / wally.toml / selene.toml / stylua.toml
```

## 開発の流れ（クラウドで完結・PJ-ALPHA と同じ）

1. Claude Code が `feature/〇〇` ブランチでコードを書き、プルリクエストを作る
2. CI（整形・静的解析・ビルド）が緑になったら、人が GitHub 上でマージする
3. `main` にマージされると、自動でビルドされ「開発用プレイス」に公開される（設定は [docs/SETUP.md](docs/SETUP.md)）
4. 人は Roblox アプリで開発用プレイスを開いて遊び、確認する

## 入れないもの（試作の範囲外）

作品名・キャラ名・ロゴ、公式キャラに似せたモデル、公式楽曲、ガチャ（有料ランダムアイテム）。キャラと曲はオリジナル／仮のもの。
