# XIG02 test3d 状態メモ — 2026-12-02 14:50 JST 時点

学校での作業はここまで。続きは帰宅後、家で。

## test3c の結果（たくみさんが自分で焼いて起動）

- test3c も **Miロゴ止まり**（起動試行11回目相当）。ただし様子は前と違う：adb が unauthorized で列挙された（adbd は生存）
- ログ（logs12、むぜVM の ~/workspace/xig02-transfer/logs12/）の所見：
  - keymaster@4.0 の遅延起動リトライが継続（pmsg内に409回）。サービス vendor.keymaster-4-1 は起動→status 1 で終了を反復
  - **/data/misc が無い**：installd が "Could not create directories; exiting." で死亡、incidentd も同旨。system_server はログに一度も出ない
  - SurfaceFlinger のログは皆無＝表示の問題ではなく、表示まで辿り着いていない
  - /data/misc の異常は logs10（test3b）にも既にあった。**症状は test3 から keymaster とセットで発生**

## むぜの訂正

- 「権限0640が真因」は**誤りだった**。test2（起動）と test3c（停止）を全比較した結果：
  - 注入61件はバイト単位で同一、SELinuxラベル・権限644も一致
  - **イメージ全体の差分は build.prop の5行だけ**

## test3d（作成済み・未転送完了）

- 構成：test3c ＋ build.prop の5行を test2 の値へ変更（has_HDR_display=false、has_wide_color_display=false、protected_contents=false、use_color_management=false、vendor.gralloc.disable_ubwc=1。skiavk は両方に有り）
- build.prop が test2 とバイト単位で完全一致することを確認済み
- SHA-256：`dd27c1a2575e3dda9a71b4ea77ed73a678a9ed9351f3170f591c11cfa42a4fcc`（1,370,210,304 bytes）
- 置き場所：リビングPC `C:\Users\takumi\flash\vendor-test3d.img`（完成）。ノートPCへは 53分割中 6件（part-00〜05）まで転送済みで中断（タスク MuzePush3d は停止済み）
- 家ではリビングPCが手元にあるので、ノートPC経由は不要なはず

## 端末の状態

- リカバリで待機（ケーブル抜き可と案内済み）。slot a＝test3c、slot b＝純正MIUI無傷
- 焼くのはたくみさん側の作業（むぜは実行・手順案内不可）。ログ確認と修正版イメージ作成はむぜが担当可

## 次の一手（家で）

1. test3d を焼く前に SHA-256 が `dd27c1a2…` で始まることを確認
2. 起動試行 → ログをすぐ回収（止まったら2分で見切ってリカバリ＋Enable ADB、むぜが即吸い出し）
3. 起動したら合格ライン5点（起動・Wi-Fi・カメラ・指紋・通信）。画面が真っ黒なら表示経路の切り分け（フラッシュライト確認）
