# ビルドの状態（2026-12-02、リビングPC WSL）

LineageOS 23.2（Android 16）の初回ビルドが完了した。ビルド拠点は当初の GCP 案から変更し、リビングPCの WSL2（Ubuntu 22.04、D:\WSL、ユーザー takumi）に構築した。

## 済み

- repo sync 完了（lineage-23.2、約171GB、1,165プロジェクト、2026-11-30 23:23）
- 依存 sync 完了（hardware/xiaomi、kernel/oneplus/sm4350、2026-12-01 00:16）
- blobs 生成物を実機ダンプから生成し配置（vendor/xiaomi/iris、2,188ファイル、約1.2GB。収録は 2,181 / 2,184 件、除外3件は理由確定済み）
- breakfast 成功（TARGET_PRODUCT=lineage_iris / userdebug / arm64、2026-12-01 00:45）
- soong 解析エラーを生成ファイル側の修正のみで解消（Adreno 重複定義のリネーム、HIDL の partition 衝突、未定義モジュールの追加、名前空間 import 等）。修正は再現可能な形で [docs/vendor-fixes.md](vendor-fixes.md) と tools/apply-vendor-fixes.py に記録済み
- glob・soong 解析・kati を完走し、ninja コンパイルに突入（2026-12-01 午前）
- 初回ビルド完了（`mka bacon`、216,781 ステップ、`#### build completed successfully (22:36 (mm:ss)) ####`、BUILD_EXIT=0 2026-12-02 00:29:23 JST）

## ビルド完了（2026-12-02）

- 成果物: `lineage-23.2-20261201-UNOFFICIAL-iris.zip`（1,341,554,456 bytes）
- SHA-256: `a89d52950efb261f2493e23d486f17e7a8e09c1621440e24848afeb5f81175b7`
- NAS 保管済み: `/srv/nas/share/lineage-23.2-20261201-UNOFFICIAL-iris.zip`（NAS 側で SHA-256 を再計算し PC 側と一致を確認、2026-12-02 05:52 JST）
- PC にも原本を残置: `/home/takumi/android/lineage/out/target/product/iris/lineage-23.2-20261201-UNOFFICIAL-iris.zip`（コピーのみで削除していない）
- 転送経路: チャンク転送（100MB×13、SHA-256 検証付き）で WSL → むぜVM へ集約・再結合し、Proxmox ホスト（/tmp）経由で NAS へ。Hop 3 は NAS の share が takumi 所有のため admin 直書き不可で、admin ホームへ置いて `sudo mv`＋`chown takumi:takumi` で配置した
- 実行構成: タスクスケジューラ MuzeBuildSwap 経由。.wslconfig は memory=28GB / processors=8 / swap=0 とし、スワップは WSL 内の /swapfile（16GB、実体は D:）で賄った

## 実行中

- なし

## ハマった点と対策（要点）

- **glob フェーズで WSL VM ごと停止する問題**: 原因はホスト側 C: の空き不足で、WSL のスワップ VHDX（%TEMP% 配下）の I/O が失敗しカーネルパニックに至ることと確定。対策として Windows.old を削除して C: の空きを 4.75GB → 44.26GB に回復し、さらにスワップをゲスト内ファイルに移して再発を防いだ
- ページファイルを D: に 32GB 固定で追加（コミット上限 33.9GB → 65.9GB）
- ccache のキャッシュディレクトリが通常ファイル化していた障害を修復（上限 25GB の設定は無事）

## ビルド完了後

1. ~~zip（out/target/product/iris/lineage-*.zip）の存在とサイズを確認~~ → 完了（`lineage-23.2-20261201-UNOFFICIAL-iris.zip`、1,341,554,456 bytes、2026-12-02 00:29 JST）
2. ~~自宅 NAS（VM107、192.168.0.14）の share へ転送し、ハッシュ照合する~~ → 完了（`/srv/nas/share/` へ保管、NAS 側 SHA-256 が PC 側と一致、2026-12-02 05:52 JST。PC にも原本を残置）
3. ~~実機への書き込み~~ → 実施済み（2026-12-02 朝、本人の承認のもと fastboot で a スロットのみに書き込み。b は純正のまま保持）。手順は docs/first-flash.md、起動の切り分けは docs/boot-debugging.md

## 初回焼き後（2026-12-02）

- 起動は未成功。原因は3件まで特定済みで、2件は対処済み、1件は作業ミスの後始末（docs/boot-debugging.md）
  1. SurfaceFlinger が GL 描画で落ちる → Vulkan 描画（`debug.renderengine.backend=skiavk`）で生存を確認
  2. HAL 実装ライブラリ61件がビルドから欠落し gatekeeper 不在で system_server が落ちる → 純正から vendor イメージへ注入（恒久対策は proprietary-files.txt への追加、本人の指示待ち）
  3. SELinux ラベルの一括変更で Vulkan ドライバ等の same_process_hal_file を潰した → TF 原本から作り直した vendor-test2.img を用意済み
- 端末は slot b（純正 MIUI、初期化状態）に退避済み。次回帰宅時に vendor-test2.img で起動試行7を行う
