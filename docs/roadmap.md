# ロードマップ

最優先は **安全・軽量・省電力** の3点（README参照）。安全の前提（復旧用ROMとバックアップ）が揃わない工程には進まない。

## Phase 0: ブートローダーアンロック待ち（〜2026-11-25）

- [x] 開発者オプションを有効化
- [x] SIMをRedmiへ移植し、Miアカウントを新規作成
- [x] Mi Unlock status への紐付け成功（2026-11-18）
- [x] iris device tree の精査（2026-11-18）: 源流は rabin-tech/device_xiaomi_iris（LOS19.1世代相当）。Seifood は vendor tree のみ（lineage-20、blobs は V13.0.9.0）。最も新しい turbo-boo のツリーは LOS23.2/24 専用で LOS21 には使えず、部品取り・設計の手本とする。詳細は research/device-tree-audit.md
- [x] LineageOS 21 移植に不足するもののリスト化（同レポートに記載。blobs再抽出、カーネルprebuilt分離、sepolicy新設、VINTF更新、AVB明示設定 等）
- [x] 実機の V14.0.26.0 への OTA 更新は **断念**（2026-11-18 確定）。状態リセット後の完全な初回適用でも product の同一箇所（extent [481373, 512]）の読み出し I/O エラーで失敗し、領域の読み出し異常と判定（research/ota-install-error.md）。初期化も product には効果がないため行わない
  - 代替として **V14.0.23.0 を土台にするプランB** に切り替え済み（Phase 2 参照）
- [x] 復旧用ROMの調査（2026-11-18）: 公式 Fastboot ROM は存在しないことが判明。有志版は最新 V14.0.21.0 で製作者の警告付き。詳細は research/stock-rom-findings.md
- [x] 復旧方針の切り替え: 自前フルダンプを本線とする手順を設計済み（[docs/safety.md](safety.md)、当日の手順は docs/unlock-day.md、ダンプは tools/dump-partitions.bat / .sh）。有志ROMはフル復旧には使わず、切り分け用途に限定する
- [x] 端末データのバックアップ（アンロックで全消去される）

待ち期間中の条件: Miアカウントをサインアウトしない、端末を初期化しない。

## Phase 1: アンロックと動作棚卸し（2026-11-25 実施）

- [x] Mi Unlock Tool でアンロックを実行（2026-11-25 成功。当日の手順書： docs/unlock-day.md）
- [x] 何も焼く前に全パーティションのフルダンプを取得（super、persist、modemst1・2、fsg、boot、dtbo、vbmeta 等。これが復旧の本線）
- [x] OTA失敗の既知箇所（product の一部領域）の読み出し確認: ダンプ時に読み取りエラー2件を確認し、ゼロ埋めで完走（物理的に可能な最良のダンプ）
- [x] 一時起動の方式確定: `fastboot boot` は abl 未対応（unknown command）のため不可。**aスロットの boot へ TWRP を書き、bスロットは無傷で残す**方式で TWRP 起動に成功
- [ ] 起動 / Wi-Fi / カメラ / 指紋 / モバイル通信（au）/ 音声 / 充電 の動作を棚卸し（カスタムROMを焼いた後に実施）

## Phase 2: LineageOS 23.2 専用ビルド（進行中）

方針変更（2026-11-29）: 当初計画の LineageOS 21（Android 14）から **LineageOS 23.2（Android 16）** へ変更。iris 用デバイスツリー（turbo-boo）が lineage-23.2 ブランチ専用のため。

- [x] ビルド環境: リビングPCの WSL2（Ubuntu 22.04、D: ドライブ）に構築（GCP 案は保留。当初候補だったノートPCの WSL 環境は 2026-11-27 に全消去済み）
- [x] repo sync 完了（lineage-23.2、約171GB、2026-11-30）。依存（hardware/xiaomi、kernel/oneplus/sm4350）も sync 済み
- [x] 土台は turbo-boo/android_device_xiaomi_iris（lineage-23.2）を採用
- [x] blobs を実機 V14.0.23.0 のダンプから生成（2,184 件中 2,181 件を収録。除外3件は理由確定済み：rfsa の重複2件＋パッケージ規則対象外1件）
- [x] soong 解析エラーを生成ファイル側（vendor/xiaomi/iris の Android.bp / iris-vendor.mk）の修正のみで解消
- [x] breakfast 成功（TARGET_PRODUCT=lineage_iris、2026-12-01 00:45）
- [ ] 初回ビルド（2026-12-01 開始、コンパイル進行中。完了後に zip を NAS へ保管）
- [ ] 最小限の Google アプリ（Play 3点セット）を組み込み
- [ ] 実機で基本動作を確認（書き込みは別途指示があるまで行わない）

## Phase 3: 軽量化・省電力の最適化

- [ ] low_RAM 設定の適用
- [ ] ZRAM / LMKD の調整
- [ ] 不要なシステムアプリ・常駐サービスの削減
- [ ] 体感セット（アニメ0.5倍、ブラー無効、ランチャー／SystemUI常駐）を適用（[docs/tuning.md](tuning.md)）
- [ ] 省電力セット（Doze強化、スキャンOFF、リフレッシュレート適応型、5G自動切替）を適用（tuning.md）
- [ ] 実機で効果を測る（起動時間、アプリ起動、メモリ使用量、画面オフ中の電池減少）。測れない調整は採用しない

## Phase 4: 上位バージョン実験

- LineageOS 23.2（Android 16）自体を常用ベースに採用したため、この実験枠は役割を終えた。今後の上位版は LineageOS のブランチ更新に追随する形で検討する
