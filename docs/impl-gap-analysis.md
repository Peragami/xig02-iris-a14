# lib/hw 実装ライブラリ欠落の解析（2026-12-04）

純正 vendor にあって fix3 vendor に無い `lib/hw`・`lib64/hw` の実装ライブラリは61件（vendor-fixes.md 項目13）。ファイル名だけの単純比較では誤判定が出るため、依存関係と消費側（サービス）の両面で検証した結果を残す。

## 先に訂正：指紋は欠落していない
- `fingerprint.default.so` はツリーの proprietary-files.txt で `vendor/lib64/hw/fingerprint.default.so:vendor/lib64/hw/fingerprint.fpc.default.so;FIX_SONAME` とリネーム指定されており、fix3 には `fingerprint.fpc.default.so` として収録済み。Lineage の `android.hardware.biometrics.fingerprint-service.xiaomi` が読むのはこの名前。
- センサーは FPC1020。impl の DT_NEEDED（libhidltransport、com.fingerprints.extension@1.0.so、libQSEEComAPI.so、fingerprint@2.1.so 等）は fix3 内で全て解決可能。

## 61件の内訳と扱い
- 大半は旧 HIDL impl で、fix3 側の AIDL サービスに置き換え済み（例：health、ir、memtrack、audio @2.0〜5.0 系）。サービス不在の impl は読み込まれないため、追加しても無害だが効果もない。
- 依存の連鎖を含めた「追加するなら必要な全集合」は86ファイル（impl 61＋interface lib 等25）。一覧は解析側に保管（`impl-add-list-full.txt`）。未解決として残るのは Lineage の system 側にあるはずの標準 HIDL ライブラリ（android.hardware.audio@2.0.so 等）と EGL/GLES 等のフレームワークライブラリのみ。
- サービスだけ残って impl が無い組み合わせ（要実機確認）：
  - `android.hardware.gnss@2.1-service-qti` ⇔ `android.hardware.gnss@2.1-impl-qti.so` が欠落
  - `android.hardware.gatekeeper@1.0-service-qti` ⇔ `android.hardware.gatekeeper@1.0-impl-qti.so` が欠落（QTI の gatekeeper サービスは自己完結の実装もあり、要 logcat 確認）
  - `android.hardware.sensors-service.xiaomi-multihal` のサブHAL（純正の sensors@2.0-service.multihal 系 rc と impl は欠落。multihal が読む sub-HAL の実在は要確認）

## 方針
一括追加はしない。今夜の fix3 起動テストで logcat の HAL 起動失敗を見て、実際に死んでいるものだけを依存込みで追加する（fix4）。ファイル名ベースの欠落判定はリネーム（fingerprint の件）で誤るため、必ず実機ログで裏を取ること。
