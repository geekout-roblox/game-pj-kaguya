# はじめての準備と PR① の動作確認

## 1. 準備（最初の1回だけ）

1. **Rokit を入れる**（ツールのバージョン管理）
   - Mac：ターミナルで `curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash`
   - Windows：PowerShell で `Invoke-RestMethod https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.ps1 | Invoke-Expression`
   - 入れたらターミナルを開き直す
2. **リポジトリを手元に持ってくる**
   ```
   git clone https://github.com/geekout-roblox/game-pj-kaguya.git
   cd game-pj-kaguya
   rokit install
   ```
   → `rokit.toml` に書いたバージョンの Rojo が入る
3. **Studio に Rojo プラグインを入れる**
   ```
   rojo plugin install
   ```
   → Studio を開き直すと、上のメニューの「プラグイン」に Rojo が出る

## 2. PR① の動作確認

1. ターミナルで、リポジトリのフォルダにいる状態で：
   ```
   rojo serve
   ```
   「Rojo server listening on port 34872」のように出れば OK（このターミナルは開いたまま）
2. Studio で **新しい Baseplate** を開く
3. プラグイン → Rojo → **Connect**
   → スクリプトが Studio に入る（ServerScriptService / ReplicatedStorage / StarterPlayer）
4. Studio の **Baseplate を消す**（Workspace の Baseplate を選んで Delete。仮のマップと重なるため）
5. 上の **Play（F5）** を押す

## 3. 確かめること

確認用に、Studio では時間を短くしてあります（昼15秒・夜15秒・朝5秒。`src/shared/Config.lua` の `Config.Debug`）。

| 見るところ | 期待すること |
| --- | --- |
| 画面上部の表示 | 「1夜目 昼 残り15秒 ライブ 100」→ 秒が減っていく |
| 昼→夜 | 表示が「夜」になり、空が暗くなる |
| 夜→朝→昼 | 朝（夕方の明るさ）→ 昼に戻り、「2夜目」になる |
| 7夜目 | 「7夜目 満月」と出る |
| 出力ウィンドウ | `[PJ-KAGUYA] 確認用の短い時間で動作中` と出て、赤いエラーが出ていない |

**負けの確認（任意）**：夜の間に、Studio の「表示 → コマンドバー」で
```
game.ReplicatedStorage:SetAttribute("LiveGauge", 0)
```
を実行（「サーバー」側で実行）→ 1夜目に戻れば OK。

**4人の確認（任意）**：テスト → クライアントとサーバー → プレイヤー数を 4 にして「開始」。4つの画面で同じ時間・同じ夜数になっていれば OK。

## 4. 本番の時間に戻すとき

`src/shared/Config.lua` の `Config.Debug.FastPhases` を `false` にする（公開サーバーでは、この設定に関係なく本番の時間で動く）。

## うまくいかないとき

- Connect できない：`rojo serve` のターミナルが開いているか、ポート番号が同じか
- 画面に何も出ない：出力ウィンドウの赤いエラーをそのまま Claude に貼る
