# Systems

PR②以降でここに追加していくモジュール（予定）。

| ファイル | PR | 役割 |
| --- | --- | --- |
| LightSystem.lua | ② | 応援の光の湧き・拾う・運ぶ・集光器 |
| MessengerSystem.lua | ③④ | 月の使いの出現・移動・体力・人数補正・満月ボス |
| LiveGaugeSystem.lua | ③④ | ライブゲージ・サビゲージ・大技 |
| WeaponSystem.lua | ③④ | ネオンソード・バブルガン・スピーカー |
| EconomySystem.lua | ⑤ | ふじゅ～・ショップ・強化・DataStore保存・ランキング |
| MonetizationSystem.lua | ⑥ | ゲームパス・デベロッパープロダクト・ProcessReceipt・復活 |
| AnalyticsSystem.lua | ⑥ | GDD「7. 分析イベント一覧」の送信 |

`GameLoop.server.lua` の `PhaseChangedServer`（BindableEvent）を購読して、昼・夜・朝に合わせて動かす。
ライブゲージは `ReplicatedStorage` の属性 `LiveGauge` を更新する（0になると GameLoop が負けとして扱う）。
