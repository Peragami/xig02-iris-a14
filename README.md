# xig02-iris-a16

Lightweight LineageOS 23.2 (Android 16) for Redmi Note 10 JE (XIG02 / iris)

Redmi Note 10 JE（型番 XIG02、au版、コードネーム iris）専用の、軽量で端末に最適化した Android 16 カスタムROMプロジェクト。

> リポジトリ名は当初計画（Android 14）から付けたが、2026-12-02 に xig02-iris-a16 へ改名した。方針は 2026-11-29 に LineageOS 23.2（Android 16）へ変更済み（iris 用デバイスツリーが lineage-23.2 ブランチ専用のため）。

## 最優先の3本柱

このプロジェクトでは、以下の3点を最優先とする。他の機能追加や上位バージョン実験は、この3点を損なう場合は採用しない。

1. **安全** — 文鎮化リスクを最小化する。復旧手段とバックアップが無い状態では焼かない（[docs/safety.md](docs/safety.md)）
2. **軽量** — 実重量（メモリ・常駐・ストレージ）と体感（アニメーション・描画・アプリ切替）の両方を軽くする（[docs/tuning.md](docs/tuning.md)）
3. **省電力** — バックグラウンド消費と画面消費を抑える。体感の軽さと両立する手段を優先し、トレードオフがあるものは適応型にする（[docs/tuning.md](docs/tuning.md)）

## 対象端末

| 項目 | 内容 |
|---|---|
| 機種 | Redmi Note 10 JE |
| 型番 | XIG02（au版、日本市場専用） |
| コードネーム | iris |
| SoC | Qualcomm Snapdragon 480 5G |
| RAM / ROM | 4GB / 64GB |
| 実機の現在版 | MIUI Global 14.0.23.0 (TKRJPKD) / Android 13（キャリア最新は 14.0.26.0） |

詳しくは [docs/device.md](docs/device.md) を参照。

## 方針（仕様 v1）

- ベース: LineageOS 23.2（Android 16）、iris 専用最適化
- デバイスツリー: turbo-boo/android_device_xiaomi_iris（lineage-23.2 ブランチ）
- Googleアプリは最小限: Play開発者サービス + Playストア + Googleサービスフレームワークの3点のみ
  （Gmail / Maps / YouTube / Chrome は入れない。必要なら後からPlayで入れる）
- 軽量化は段階的に行う
  1. まず素の状態で起動・Wi-Fi・カメラ・指紋・モバイル通信を確認
  2. その後に low_RAM 設定、ZRAM / LMKD 調整、不要なシステムアプリ・常駐サービスの削減
- FeliCa / おサイフケータイは割り切って対象外とする（カスタムROMでは動かない可能性が高い。eSIMも同様）

## 現在のステータス

- 2026-11-18: Mi Unlock status への紐付け成功（「正常に追加されました」）
- 2026-11-25: **ブートローダーアンロック成功**。全パーティションのフルダンプ取得済み（復旧の本線。XIG02 に公式 Fastboot ROM は存在しない）
- 2026-11-29: 方針を LineageOS 23.2（Android 16）に変更
- 2026-11-30〜12-01: ビルド環境をリビングPCの WSL2（Ubuntu 22.04、D: ドライブ）に構築。repo sync 完了（約171GB）、blobs は実機ダンプ由来で 2,181 / 2,184 件を収録、breakfast 成功
- 2026-12-01: **初回ビルド実行中**（13:52 時点でコンパイル 41%、216,781 ステップ中 90,128）。詳細は [docs/build-prep-status.md](docs/build-prep-status.md)
- 2026-12-02: 初回ビルド成功・初回焼き。以後の起動切り分けは [docs/boot-debugging.md](docs/boot-debugging.md) と status-test3c / test3d の各記録
- 2026-12-03: 焼かれていた ROM が「.26 カーネル ＋ .23 vendor」の計画違反の混成だったことを実測で発見し、カーネルセットを .23 純正に統一。さらにビルドのモジュール strip 工程が純正モジュールを読み込み不能に書き換えていたことを特定し、strip 無効化で再ビルド中。詳細は [docs/kernel-23-fix.md](docs/kernel-23-fix.md)
- ビルド完了後の zip は自宅 NAS へ保管予定。**実機への書き込みは、別途指示があるまで行わない**

進め方は [docs/roadmap.md](docs/roadmap.md)、アンロック手順は [docs/unlock.md](docs/unlock.md)、安全ルールは [docs/safety.md](docs/safety.md)、軽量・省電力の調整は [docs/tuning.md](docs/tuning.md) を参照。

## 注意

- ブートローダーのアンロックで端末のデータは全て消去される。必ず事前にバックアップすること
- カスタムROMでは Play ストアで「デバイス未認定」と表示される可能性があり、銀行系など一部アプリが使えないことがある
- このリポジトリにはコードと設定だけを置く。vendor blobs、純正ROMイメージ、ビルド成果物の zip / img は含めない（`.gitignore` で除外済み）

## ライセンス

未定（Android / LineageOS の慣例に合わせて後日決定する）
