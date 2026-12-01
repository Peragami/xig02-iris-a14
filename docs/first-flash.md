# 初回焼き手順と初回起動テスト（実施済み）

LineageOS 23.2 の初回ビルドを実機へ焼いた記録。**2026-12-02 朝に実施**。当初計画の TWRP サイドロード方式は使わず、**fastboot で a スロットだけに書く方式**に変更した（理由は後述）。起動はまだ成功しておらず、切り分けの経過は [docs/boot-debugging.md](boot-debugging.md) に記録している。

## 前提（実施時点の端末状態）

- 現在のアクティブスロットは **b**（純正 MIUI V14.0.23.0 が起動する）
- **a スロットの boot には TWRP が書き込み済み**、b は無傷
- `fastboot boot` は abl 未対応のため使えない
- 全パーティションダンプ取得済み（復旧の本線。戻し方は docs/restore.md）
- 公式 Fastboot ROM は存在しない。再ロックは絶対にしない（docs/safety.md）

## 事前チェック（実施済み）

- [x] zip の SHA-256 が NAS 転送時のハッシュと一致（`a89d5295…f81175b7`、1,341,554,456 bytes）。メタデータも ota-type=AB、対象 iris/XIG02 で正しい
- [x] 端末の電池 96%
- [x] `adb devices` / `fastboot devices` で接続が見える（fastboot ドライバは下記の注意参照）
- [x] ダンプの保管場所（むぜVM の dump-home、19GB）が無事
- [x] 現在スロット b ＝ 純正、焼くのは a のみ、戻しは `set_active b`

## 方式変更：サイドロードではなく fastboot で a のみに書く

当初手順の TWRP サイドロードは「起動中リカバリの反対側スロット」に入る仕組みのため、TWRP が a にある状態では **無傷で残したい b（純正）を上書きしてしまう**。そこで zip と同一内容のイメージを fastboot で a スロットだけに書く方式に変更した。

イメージの出所にも注意：out 直下の `.img` 一式と target-files（TF）の `IMAGES/*.img` は全10点で SHA-256 が一致しなかった。**検証済み zip の payload が実際にインストールする内容は TF 側**と判断し、焼いたのは TF 版に統一した。

## 実施した手順

ガード：スクリプト冒頭で `getvar product`（**XIG02**。ブートローダ上の product 名は "iris" ではない）と `current-slot`（b）を確認し、想定外なら書く前に中止する。

1. Phase 1（bootloader fastboot）：`flash boot_a / vendor_boot_a / dtbo_a / vbmeta_a / vbmeta_system_a`（TF版イメージ）
2. `set_active a` → `reboot fastboot` で fastbootd（Lineage リカバリ経由）を起動
3. `snapshot-update cancel`（MIUI の失敗した OTA のスナップショット残骸対策）
4. Phase 2（fastbootd）：`flash system_a / system_ext_a / product_a / vendor_a / odm_a`
5. `erase metadata` ＋ `fastboot -w`（userdata 消去。ただし自動フォーマットはされなかったため、別途 Lineage リカバリの Factory reset → Format data を実施）
6. **ファームウェア系パーティション（abl / modem 等）には一切触らない**（anti-rollback 回避）

## 注意点（実施で判明したこと）

- **fastboot ドライバ**：Google USB ドライバ r13 の `android_winusb.inf` には XIG02 の fastboot 用 PID（`VID_18D1&PID_D00D`）のエントリが存在しない。Windows Update 経由で配信される "Google, Inc. - Android Bootloader Interface" を入れると認識する
- **A/B のリトライ消費**：起動失敗だけでなく **リカバリ起動も試行回数を消費する**。7 回でスロット a は unbootable になり、b へ自動フォールバックした（実際に発動を確認済み）。`set_active a` でリトライ回数はリセットされる
- **boot_a を焼くと TWRP は消え、Lineage リカバリになる**
- データ初期化は両スロット共通（userdata は共有）。純正に戻っても初期化状態で起動する

## 失敗時の戻し方（検証済みの手順）

1. fastboot モードで起動する
2. `fastboot set_active b`（純正スロット）で戻し、再起動して純正が起動することを確認する
3. 起動ログは Lineage リカバリの Enable ADB 経由で `/sys/fs/pstore/`（console-ramoops-0 / pmsg-ramoops-0）から取得する（docs/boot-debugging.md）
4. スロット切替でも戻らない場合は docs/restore.md のダンプ復元へ

## 初回起動テストチェックリスト

起動できたら、上から順に確認する。ダメだった項目は「症状＋その時点のログ」をセットで記録する。

- [ ] 起動（ロゴ → アニメーション → セットアップ完了）
- [ ] 画面（タッチ、明るさ調整、自動回転）
- [ ] Wi-Fi（接続、IP取得、通信）
- [ ] モバイル通信（SIM認識、アンテナ、データ通信）※SIM は任意のタイミングで
- [ ] 通話・SMS（発着信、マイク・スピーカー）
- [ ] カメラ（前後、写真・動画、フラッシュ）
- [ ] 指紋認証（登録と解除）
- [ ] 音声（メディア再生、着信音、イヤホン）
- [ ] Bluetooth（ペアリング）
- [ ] GPS（位置取得）
- [ ] センサー（明るさ、近接、加速度）
- [ ] 充電（USB充電、電池残量の増減が自然か）
- [ ] 再起動（通常再起動、再起動ループが無いか）
- [ ] スリープと復帰（画面オフ中の電池減少、復帰時の異常）

全部を通す必要はなく、**起動・Wi-Fi・カメラ・指紋・通信** の5点が初回の合格ライン。それ以外は常用しながら詰める。現状は「起動」自体を切り分け中（docs/boot-debugging.md）。

## ビルド zip の NAS 保管（実施済み）

1. zip の SHA256 をビルド側（WSL）で記録する：`sha256sum lineage-*.zip`
2. リビングPCから LAN 経由で NAS（VM107、192.168.0.14）の share フォルダへコピーする
3. コピー先でハッシュを再計算し、一致を確認する
4. ファイル名・サイズ・ハッシュを docs/build-prep-status.md に記録する
