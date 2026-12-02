# 開発ルール

開発は Claude Code で行います。このファイルの要点は `CLAUDE.md` にもまとめてあり、Claude Code が自動で読み込みます。ルールを変えたら両方を更新してください。

---

## 1. ブランチ・コミット・プルリクエスト

- `main` ブランチへの直接 push は禁止。必ずプルリクエスト（PR）を作る
- ブランチ名: `feature/〇〇`（機能追加）、`fix/〇〇`（不具合修正）、`chore/〇〇`（設定・整理）。〇〇は英小文字とハイフン（例: `feature/coin-shop`）
- コミットメッセージは日本語で、先頭に種類を付ける
  - `追加:` 新機能 / `修正:` 不具合修正 / `変更:` 仕様変更 / `整理:` リファクタリング・設定
  - 例: `追加: ショップでコインを使ってアイテムを購入できるようにした`
- PR は CI の通過とレビューを条件にマージする。PR には Notion のタスク URL を記載する
- プレイヤーに影響するアップデートは、Notion「🧪 施策・検証ログ」に仮説・対象KPIを登録してから出し、PR に施策ID（EXP-〇〇）を記載する

---

## 2. 命名規則

### 2-1. コード

| 対象 | 書き方 | 例 |
|---|---|---|
| モジュール・ファイル名 | PascalCase | `CoinService`, `ShopController` |
| サーバー機能 | 末尾に `Service` | `DataService` |
| クライアント機能 | 末尾に `Controller` | `HudController` |
| 変数・関数 | camelCase | `coinAmount`, `giveReward()` |
| 真偽値 | `is` / `has` / `can` で始める | `isOpen`, `hasPass`, `canBuy` |
| 定数 | UPPER_SNAKE_CASE | `MAX_COINS` |
| 型（type） | PascalCase | `PlayerData` |
| モジュール内だけで使う関数 | 先頭に `_` | `_validateAmount()` |

### 2-2. Studio 上のオブジェクト

| 対象 | 書き方 | 例 |
|---|---|---|
| RemoteEvent | 動詞＋目的語（PascalCase） | `RequestPurchase`, `CoinsChanged` |
| RemoteFunction | `Get` で始める | `GetShopItems` |
| Remote の置き場所 | `ReplicatedStorage.Remotes` にまとめる | — |
| CollectionService のタグ | PascalCase | `Collectible`, `KillBrick` |
| Attribute（属性） | PascalCase | `Price`, `RespawnTime` |
| Workspace のフォルダ | PascalCase | `Map`, `Spawns`, `Interactables` |

### 2-3. アセット

形式: `種別_カテゴリ_名前_番号`

| 種別 | 例 |
|---|---|
| MDL（3Dモデル） | `MDL_Prop_Barrel_01` |
| TEX（テクスチャ） | `TEX_Ground_Grass_01` |
| UI（UI部品） | `UI_Btn_Shop` |
| ICO（アイコン） | `ICO_Item_Sword_01` |
| ANM（アニメーション） | `ANM_Player_Jump_01` |
| SFX（効果音） | `SFX_Coin_Get` |
| BGM（音楽） | `BGM_Lobby_01` |
| VFX（エフェクト） | `VFX_Hit_Spark_01` |

- アセットの元データ（.blend、.psd、.fig など）は Git ではなく Google Drive のタイトル別フォルダに保管する
- Roblox にアップロードしたアセットの ID は、コードに直接書かず `src/shared/Assets.luau` にまとめる（例: `Assets.SFX_Coin_Get = "rbxassetid://123..."`）

### 2-4. ゲーム内の設定値・データ

| 対象 | ルール | 例 |
|---|---|---|
| ゲームパス・デベロッパープロダクトの ID | `src/shared/Products.luau` にまとめる | `Products.VIP_PASS = 123456` |
| DataStore の名前 | `用途_v番号` | `PlayerData_v1` |
| 分析イベント名 | snake_case で `対象_動作` | `shop_purchase`, `tutorial_complete` |
| 数値の調整値（価格・報酬・時間など） | コードに直接書かず `Constants` か設定モジュールにまとめる | `Constants.DAILY_REWARD = 100` |

---

## 3. コーディング規約

### 3-1. 基本

- ファイル先頭に `--!strict` を付け、外部から呼ばれる関数には型を書く
- 書式は StyLua に任せ、書式について議論しない（Claude Code の編集時に自動整形。手動なら `stylua src`）
- コメントは日本語で書く。「何をしているか」より「なぜそうしているか」を書く
- `wait()`、`spawn()`、`delay()` などの古い関数は使わず、`task.wait()`、`task.spawn()`、`task.delay()` を使う
- 動作確認用の `print` は PR を出す前に消す。残す必要があるログは `Constants.DEBUG` が `true` のときだけ出す

### 3-2. 構造

- サーバー → `Services`、クライアント → `Controllers`、共通 → `shared` に置く
- `shared` から `server` / `client` のモジュールを読み込まない
- データ保存・課金・分析イベント送信は、他タイトルでも使える形でモジュール化する（将来 `studio-core` に移すため）

### 3-3. メモリリーク対策

- イベント接続（`:Connect()`）は、不要になったら `:Disconnect()` する
- プレイヤーごとに作ったデータや接続は、`PlayerRemoving` で必ず片付ける

### 3-4. データ保存（DataStore）

- DataStore の読み書きは必ず `pcall` で囲み、失敗時は時間を空けて再試行する
- 保存処理はプレイヤー退出時・サーバー終了時（`game:BindToClose`）・定期保存の3つで行う
- データ構造を変えるときは、古いデータを新しい形に変換する処理を必ず入れる（いきなり DataStore 名を変えるとデータが消えたように見える）
- データ保存の仕組みは自作せず、実績のあるライブラリの採用を技術リードが判断する

### 3-5. 国・地域・年齢による制約

- 有料ランダム要素、外部サービスへの言及・誘導、有料アイテムの取引・交換、年齢で使える機能が変わるものは、実装前に統括の判断を得る（Notion「コンプライアンス・チェックリスト」参照）
- 実装では `PolicyService` でプレイヤーごとの制限を判定し、制限対象のプレイヤーには該当機能を表示しない
- 企画とのずれに気づいたら、実装で勝手に吸収せず、Notion「🔀 企画変更ログ」で提案して判断を待つ


---

## 4. セキュリティ（必読）

- **クライアントから届く値は信用しない。** RemoteEvent / RemoteFunction で受け取った値は、必ずサーバー側で型・範囲・回数（連打対策）を検証する
- 通貨やアイテムの付与・課金処理は必ずサーバー側で行う
- 課金の付与処理（`ProcessReceipt`）は、二重付与・付与漏れが起きないように実装し、PR で必ずレビューを受ける
- プレイヤーデータの保存処理を変更するときは、PR に影響範囲を明記する
- API キーやパスワードをコードにもコミットにも含めない

---

## 5. 開発用・本番用のプレイス

- 開発中の動作確認は **開発用プレイス** で行い、プレイヤーが遊ぶ **本番用プレイス** に直接公開しない
- 開発用プレイスへは、main へのマージ時に GitHub Actions が自動で公開する。**プレイスの正本は GitHub** で、Studio で直接加えた変更は次の公開で上書きされる
- Studio で地形やモデルを作った場合は `.rbxm` で書き出し、`world/` に追加するプルリクエストを出す
- 本番への公開は、ゲームディレクターの承認を得てから行う
- DataStore は開発用と本番用でデータが混ざらないようにする

---

## 6. AI（Claude Code）の利用

- ルールは `CLAUDE.md` に集約している。ルールを変えたら `CLAUDE.md` も更新する
- **提出者は Claude Code が書いた内容を理解し、Studio で動作確認したうえで PR を出す**
- 生成コードの責任は提出者にある

---

## 7. ツールのバージョン

`rokit.toml` で固定しています。更新するときは `.github/workflows/ci.yml` のバージョンも同時に変更してください。
