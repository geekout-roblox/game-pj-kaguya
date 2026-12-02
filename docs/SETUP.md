# 動作確認のしかた

## A. 開発用プレイスで確認する（おすすめ・PCに何も入れなくてよい）

### 最初の1回だけ：自動公開の設定

1. Roblox の Creator Hub で、開発用のエクスペリエンスを用意する（公開範囲は自分・チームのみ、最大人数は **4**）
2. Creator Hub で Open Cloud の APIキーを作る。権限は「このエクスペリエンスへのプレイスの公開」だけにする
3. GitHub の `game-pj-kaguya` → Settings → Secrets and variables → Actions で登録する
   - Secrets：`ROBLOX_API_KEY`（APIキー。誰にも見せない・どこにも書かない）
   - Variables：`ROBLOX_UNIVERSE_ID`（エクスペリエンスのID）、`ROBLOX_PLACE_ID`（プレイスのID）
4. Actions の「開発用プレイスへ公開」を手動で一度実行して、公開されるか確認する

### いつもの流れ

1. Claude Code がプルリクエストを作る → CI が緑になったら GitHub 上でマージ
2. 数分で開発用プレイスに自動公開される
3. Roblox アプリ（スマホ・PC）で開発用プレイスを開いて遊ぶ

※ 公開サーバーでは本番の時間（昼120秒・夜150秒・朝30秒）で動きます。

## B. Studio で確認する（PCで細かく見たいとき）

1. 準備（最初の1回）
   ```
   git clone https://github.com/geekout-roblox/game-pj-kaguya.git
   cd game-pj-kaguya
   rokit install
   rojo plugin install
   ```
2. 確認したいブランチに切り替える（例：`git switch feature/cheer-light`）
3. `rojo serve` → Studio で新しい Baseplate を開く → プラグイン → Rojo → Connect
4. Workspace の灰色の床（Baseplate）を消す（仮マップと重なるため）→ Play

Studio では確認用に時間が短くなります（昼15秒・夜15秒・朝5秒。`src/shared/Config.luau` の `Config.Debug`）。

## うまくいかないとき

- 出力ウィンドウの赤いエラーを、そのまま Claude に貼る
- 自動公開が失敗する：APIキーの権限と、エクスペリエンス・プレイスのIDを確認する
