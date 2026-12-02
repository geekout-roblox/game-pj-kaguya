# CLAUDE.md

このファイルは Claude Code がこのリポジトリで作業するときの指示書です。
開発基盤（フォルダ構成・規約・CI・自動公開）は PJ-ALPHA（game-pj-alpha）と同じです。下の「PJ-KAGUYA 固有のルール」を先に読んでください。

## PJ-KAGUYA 固有のルール

### 作業の前に読むもの
1. Notion「PJ-KAGUYA 試作の指示書 v1」 https://app.notion.com/p/42a68185fa0781238e04ce9d015d21a6
2. Notion「PJ-KAGUYA GDD（試作版）」 https://app.notion.com/p/42a68185fa0781f7a9f9e92c6070dbb3
3. このリポジトリの README.md と docs/PR_PLAN.md

指示書と GDD が食い違うときは GDD が優先。

### 守ること
- 調整値（時間・敵の数・価格など）は `src/shared/Config.luau`（PJ-ALPHA の Constants にあたる）に置き、コードに直接書かない
- ゲームパス・商品ID は `src/shared/Products.luau`、アセットID は `src/shared/Assets.luau`
- 倒した月の使いは「キラキラ消えて月へ帰る」演出。血・倒れる表現は使わない
- 1プルリクエスト＝docs/PR_PLAN.md の1段階。説明に「やったこと／Studioで確認してほしい手順／流用したPJ-ALPHAのコード」を書く
- 昼・夜・朝の状態は `PhaseService` が持つ。他のサービスは `PhaseService.phaseChanged` を購読し、ライブゲージは `PhaseService:damageLiveGauge()` で減らす

### やってはいけないこと
- 作品名・キャラ名・ロゴ、公式キャラに似せた素材、公式楽曲の使用（キャラ・曲はオリジナル）
- 本番の課金商品の作成・価格設定・公開設定の変更（人が行う。開発中はテスト用商品）

### 命名
- アセット：`map_town_01`、`enemy_messenger_small` など GDD「6. アセット一覧」に従う
- 分析イベント：snake_case（GDD「7. 分析イベント一覧」）

---

## 共通ルール（PJ-ALPHA と同じ）

### 基本ルール

- **返信・コメント・コミットメッセージ・PRの説明は必ず日本語で書く**
- 作業前に CONTRIBUTING.md の開発ルールに従う
- 不明点や仕様の判断が必要な点は、推測で進めずに質問する
- メンバーごとにPC（Windows / macOS）やアカウントが異なる。絶対パスや特定のOSでしか動かないコマンド・設定をリポジトリに書き込まない
- ツールが見つからない場合は、勝手に別の方法でインストールせず、`rokit install` の実行を案内する

### プロジェクト概要

GeekOut の Roblox タイトル用リポジトリ。**作業はクラウドで完結させる**：AI は GitHub 上でコードを編集してプルリクエストを作り、人がマージすると GitHub Actions が自動でビルドして開発用プレイスに公開する。人は Roblox アプリで遊んで確認する。
言語は Luau。ファイル先頭に必ず `--!strict` を付ける。

### フォルダ構成と配置先

| フォルダ | Studio上の配置先 | 用途 |
|---|---|---|
| `src/server/` | ServerScriptService.Server | サーバー処理 |
| `src/server/Services/` | 同上 | サーバー機能（1機能1ファイル、`〇〇Service.luau`） |
| `src/client/` | StarterPlayerScripts.Client | クライアント処理 |
| `src/client/Controllers/` | 同上 | クライアント機能（1機能1ファイル、`〇〇Controller.luau`） |
| `src/shared/` | ReplicatedStorage.Shared | サーバー・クライアント共通 |
| `world/` | Workspace | 地形・モデル。Studioで作ったものは `.rbxm` で書き出してここに置く |
| `Packages/`, `ServerPackages/` | ReplicatedStorage / ServerScriptService | Wallyが生成。**直接編集しない** |

Services / Controllers に置いたモジュールは `src/shared/Loader.luau` が自動で読み込み、`Init` → `Start` の順に呼ぶ。
新しい機能は `ExampleService.luau` / `ExampleController.luau` の形に合わせて作る。

### 作業後の確認

実行できる環境では、次の3つを実行して成功を確認する。実行できない環境では、プルリクエストのCIの結果（整形・静的解析・ビルド）がすべて緑になったことを確認してから完了とする。

```
stylua src
selene src
rojo build -o build.rbxl
```

（`build.rbxl` は確認用。コミットしない）

### 開発用プレイスへの公開について

- main にマージされると、GitHub Actions が自動で開発用プレイスに公開する。公開のたびにプレイスは GitHub の内容で上書きされる
- Studio で直接作られた変更は消えるため、地形やモデルの変更は `world/` に `.rbxm` として追加する形を人に案内する
- APIキーなどの秘密情報は GitHub の Secrets にだけ置く。コード・設定ファイル・プルリクエスト・会話に書かない
- ローカルPCでの作業（`rojo serve` など）を前提にした手順を人に求めない

### コーディング規約（詳細は CONTRIBUTING.md）

- モジュール・ファイル名: PascalCase / 変数・関数: camelCase / 定数: UPPER_SNAKE_CASE / 真偽値: is・has・can で始める
- RemoteEvent は `ReplicatedStorage.Remotes` にまとめ、動詞＋目的語で命名する（例: `RequestPurchase`）
- アセットID は `src/shared/Assets.luau`、ゲームパス・商品ID は `src/shared/Products.luau`、調整値は `Constants` にまとめ、コードに直接書かない
- `wait()` / `spawn()` / `delay()` は使わず `task` ライブラリを使う
- イベント接続は不要になったら Disconnect し、プレイヤーごとのデータは `PlayerRemoving` で片付ける
- DataStore の読み書きは pcall で囲み、再試行する。データ構造の変更時は変換処理を入れる
- 動作確認用の print は作業完了前に消す
- コミットメッセージは日本語で、先頭に `追加:` `修正:` `変更:` `整理:` を付ける
- データ保存・課金・分析イベント送信は、他タイトルでも使える形でモジュール化する

### セキュリティ（最優先）

- RemoteEvent / RemoteFunction でクライアントから受け取った値は信用せず、サーバー側で型・範囲・回数を検証する
- 通貨・アイテムの付与、課金処理は必ずサーバー側で行う。`ProcessReceipt` は二重付与・付与漏れが起きない実装にする
- 本番用プレイスへの公開は行わない（人が承認して行う）
- プレイヤーデータの保存処理を変更する場合は、影響範囲を必ず報告する
- APIキーやパスワードをコードに書かない

### 企画とのずれに気づいたとき（必ず人に提案する）

- 実装中に、GDD（企画）と実際の作りがずれてきた、または企画を変えた方がよいと判断した場合は、**自分で企画や仕様を変えずに作業を止め、人に提案する**
- 提案は Notion「🔀 企画変更ログ」にテンプレート集「企画変更提案」の形で登録し、Slack #team-ai-game-hub に【提案】タグで投稿する
- **根拠やエビデンス（プレイの所感、KPI、施策・検証ログ、Robloxの動向、実装上の制約など）があれば必ず示す。** ない場合は「根拠なし（仮説）」と明記し、確かめ方も書く
- 判断が出るまで、その変更を前提にした実装は進めない

### 国・地域・年齢による制約がある機能

- 次の機能を実装する前に作業を止め、Notion「コンプライアンス・チェックリスト」の流れで人（統括）の判断を待つ
  - 有料ランダム要素（ガチャ等）
  - Discord・SNSなど外部サービスへの言及・誘導
  - 有料アイテムの取引・交換
  - 年齢によって使える機能が変わるもの、その他国ごとに扱いが変わりそうなもの
- 実装するときは `PolicyService` でプレイヤーごとの制限を判定し、制限対象のプレイヤーには該当機能を表示しない

### Git の運用

- `main` に直接コミット・push しない。`feature/〇〇`、`fix/〇〇`、`chore/〇〇` ブランチで作業する
- コミットは機能単位で小さく分ける
- PR の説明には変更内容、Studioで確認してほしい点、Notion のタスクURLを書く
- プレイヤーに影響するアップデートの PR には、Notion「🧪 施策・検証ログ」の施策ID（EXP-〇〇）と、その施策の仮説・対象KPIを書く。登録がなければ、PRを作る前に登録を依頼する

### やってはいけないこと

- 人が決めたルールや方針を、AIの判断で削除・変更しない。不要だと思った場合は理由を添えて人に提案する

### できないこと（人が行う）

- Roblox Studio での動作確認・プレイテストは人が行う。作業完了時に「Studioで確認してほしい手順」を箇条書きで伝える
