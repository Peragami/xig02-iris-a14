# ビルドの状態（2026-12-01、リビングPC WSL）

LineageOS 23.2（Android 16）の初回ビルドを実行中。ビルド拠点は当初の GCP 案から変更し、リビングPCの WSL2（Ubuntu 22.04、D:\WSL、ユーザー takumi）に構築した。

## 済み

- repo sync 完了（lineage-23.2、約171GB、1,165プロジェクト、2026-11-30 23:23）
- 依存 sync 完了（hardware/xiaomi、kernel/oneplus/sm4350、2026-12-01 00:16）
- blobs 生成物を実機ダンプから生成し配置（vendor/xiaomi/iris、2,188ファイル、約1.2GB。収録は 2,181 / 2,184 件、除外3件は理由確定済み）
- breakfast 成功（TARGET_PRODUCT=lineage_iris / userdebug / arm64、2026-12-01 00:45）
- soong 解析エラーを生成ファイル側の修正のみで解消（Adreno 重複定義のリネーム、HIDL の partition 衝突、未定義モジュールの追加、名前空間 import 等）。修正は再現可能な形で [docs/vendor-fixes.md](vendor-fixes.md) と tools/apply-vendor-fixes.py に記録済み
- glob・soong 解析・kati を完走し、ninja コンパイルに突入（2026-12-01 午前）

## 実行中

- 初回ビルド（`mka bacon`、216,781 ステップ）。2026-12-01 13:52 時点で 41%（90,128 / 216,781）、FAILED 0件
- 実行構成: タスクスケジューラ MuzeBuildSwap 経由。.wslconfig は memory=28GB / processors=8 / swap=0 とし、スワップは WSL 内の /swapfile（16GB、実体は D:）で賄う
- ビルド中は takumi からログアウト・再起動しないこと（WSL が止まる）

## ハマった点と対策（要点）

- **glob フェーズで WSL VM ごと停止する問題**: 原因はホスト側 C: の空き不足で、WSL のスワップ VHDX（%TEMP% 配下）の I/O が失敗しカーネルパニックに至ることと確定。対策として Windows.old を削除して C: の空きを 4.75GB → 44.26GB に回復し、さらにスワップをゲスト内ファイルに移して再発を防いだ
- ページファイルを D: に 32GB 固定で追加（コミット上限 33.9GB → 65.9GB）
- ccache のキャッシュディレクトリが通常ファイル化していた障害を修復（上限 25GB の設定は無事）

## ビルド完了後

1. zip（out/target/product/iris/lineage-*.zip）の存在とサイズを確認
2. 自宅 NAS（VM107、192.168.0.14）の share へ転送し、ハッシュ照合する（実施は指示があるまで行わない）
3. 実機への書き込みは別途指示があるまで行わない。初回は家で、片側スロットのみに入れ、もう片側は純正のまま残す。手順と初回起動テストは docs/first-flash.md
