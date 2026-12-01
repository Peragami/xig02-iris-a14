# ソースツリー側パッチ

blob生成ファイル側の修正（[vendor-fixes.md](vendor-fixes.md)）とは別に、LineageOS 23.2 のソースツリー自体へ当てた修正の記録。再現時は `patch -p1 < tools/source-patches/<name>.patch` の形で当てる。

## reference-ril-ril-headers.patch（2026-12-01）

- 症状: ビルドが 82% で失敗。`hardware/ril/reference-ril/reference-ril.c:18:10: fatal error: 'telephony/ril_cdma_sms.h' file not found`
- 原因: `libreference-ril` の Android.bp にヘッダーライブラリの参照がなく、`hardware/ril/include` が include パスに入っていなかった。ヘッダー自体は `hardware/ril/include/telephony/ril_cdma_sms.h` に存在し、`ril_headers`（hardware/ril/Android.bp で定義、export_include_dirs: ["include"]）が正規の参照先。
- 修正: `libreference-ril` に `header_libs: ["ril_headers"]` を1行追加。
- 適用の承認: 2026-12-01、たくみさんの明示OKを得て実施（ツリーの実質変更は指示待ちという運用ルールのため）。
