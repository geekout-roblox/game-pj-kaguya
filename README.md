# game-pj-kaguya（PJ-KAGUYA・仮）

満月ライブ防衛ゲームの試作リポジトリです。

> 昼にファンの光を集めて、満月の夜にライブとポップな武器で、月から迎えにくる使いからかぐやを守る。

## まず読むもの

| 資料 | 場所 |
| --- | --- |
| コンセプト共創ページ（企画の全体・画像） | https://app.notion.com/p/42a68185fa0781f09018e996c9593709 |
| GDD（試作版） | https://app.notion.com/p/42a68185fa0781f7a9f9e92c6070dbb3 |
| 試作の指示書 v1（開発AI向け） | https://app.notion.com/p/42a68185fa0781238e04ce9d015d21a6 |
| 開発AIのルール | [CLAUDE.md](CLAUDE.md) |

記録の正本は Notion です。企画を変えるときは Notion の「🔀 企画変更ログ」に提案してから。

## 遊びの流れ

1. **昼（120秒）**：街に湧く「応援の光」を拾ってステージの集光器へ運ぶ
2. **夜（150秒）**：月の使いが3本の通り道からステージへ。武器で追い返す。ライブゲージが0で負け
3. **朝（30秒）**：ふじゅ～を受け取り、ショップで強化 → 次の夜へ（終わりなし。7夜ごとに満月ボス）

1サーバー最大4人。負けたら1夜目から（ふじゅ～と購入品は残る）。

## フォルダ構成

```
default.project.json     Rojo の設定
src/
  shared/
    Config.lua           数値はすべてここ（人が調整する場所）
    Remotes.lua          サーバーとクライアントの通信名
  server/
    GameLoop.server.lua  昼・夜・朝の切り替え（終わりなし）
    PlaceholderMap.server.lua  仮のマップ（本物を置いたら消す）
    Systems/             光・月の使い・武器・経済・課金など（順に追加）
  client/
    Hud.client.lua       画面表示（仮）
docs/
  PR_PLAN.md             プルリクエストの順番と確認項目
```

## 開発のしかた

- **はじめての準備と動作確認の手順：[docs/SETUP.md](docs/SETUP.md)**
- [Rojo](https://rojo.space/)（バージョンは `rokit.toml`）で Studio と同期します：`rojo serve` → Studio の Rojo プラグインで Connect
- Studio では確認用に昼・夜・朝が短くなります（`Config.Debug`）
- 開発用プレイスの最大人数は **4** に設定（Creator Hub）
- プルリクエストは [docs/PR_PLAN.md](docs/PR_PLAN.md) の順で。各段階の終わりに Studio で人が遊んで確認
- PJ-ALPHA（`game-pj-alpha`）のコード流用は OK。流用した部分はプルリクエストに書く

## 入れないもの（試作の範囲外）

作品名・キャラ名・ロゴ、公式キャラに似せたモデル、公式楽曲、ガチャ（有料ランダムアイテム）。キャラと曲はオリジナル／仮のもの。
