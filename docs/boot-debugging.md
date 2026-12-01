# 初回起動の切り分け記録（2026-12-02）

初回焼き（docs/first-flash.md）後の起動失敗を、ログに基づいて切り分けた記録。結論から言うと、起動を阻んでいたのは単一の原因ではなく、**世代差に起因する3つの独立した問題**だった。うち2つは対処済み、1つは作業ミスの後始末で、次回試行用のイメージは準備完了している。

## 現在の状態（2026-12-02 08:30 時点）

- 端末は **slot b（純正 MIUI、初期化状態）に退避済み**。いつでも再開できる
- slot a には LineageOS 23.2 が入っているが、後述のラベル問題を持つ vendor が入った状態
- 次回試行用に **vendor-test2.img**（TF原本＋プロパティ変更＋実装ライブラリ注入のみ。SELinux ラベルの保持を検証済み）をリビングPCに用意済み
- 恒久対策（ツリー側の修正）は未実施。いずれも本人の指示待ち

## 切り分け手法

- システム起動中は **adb が一切列挙されない**（原因未解決）。そのため起動ログは、fastboot → Lineage リカバリ → Advanced → Enable ADB の経路で `/sys/fs/pstore/console-ramoops-0` と `pmsg-ramoops-0` を取得して読んだ
- pstore は直近1回の起動分のみ。取得前に次の起動をかけると消える点に注意
- 画面の状態（ロゴのまま／ロゴが消えた／真っ暗）は本人が目視で報告し、ログと突き合わせた

## 起動試行ログ

| # | vendor の構成 | 画面 | ログ所見 |
|---|---|---|---|
| 1 | 純正ビルドのまま | Miロゴで静止 | SurfaceFlinger がクラッシュループ（下記・原因1）。init が4秒地点までは正常 |
| 2 | #1＋リカバリで Format data | Miロゴで静止 | 339秒以上進行しアプリ起動中まで進むが SF は同じ abort で反復死。/data は無実と確定 |
| 3 | 色域/HDR系OFF＋RenderEngine GL固定、vbmeta の verity 無効化 | Miロゴで静止 | SF の abort は同一（primeCache 経路はプロパティで回避できず） |
| 4 | #3＋UBWC 無効 | Miロゴで静止 | ログは A/B リトライ枯渇による slot 切替で取得できず（画面所見のみ） |
| 5 | **RenderEngine を Vulkan に変更**（debug.renderengine.backend=skiavk） | **ロゴが消えた**（真っ暗） | **SF は一度も落ちず生存**。SystemServer がサービス群を起動し bootanimation も再生。しかし system_server が Gatekeeper 不在で例外死しループ（原因2） |
| 6 | #5＋実装ライブラリ61件を注入（ただしラベル一括変更のミス混入） | Miロゴで静止 | **SF が "Could not initialize Vulkan RenderEngine!" で44回死**（原因3）。#5より後退 |

## 原因1：SurfaceFlinger が GL 描画パスで落ちる（対処済み）

- tombstone のスタック：`SurfaceFlinger::primeCache` → `Cache::primeShaderCache` → `drawHolePunchLayer` → `SkiaRenderEngine::drawLayers` → `GaneshBackendTexture::makeSurface` で abort
- abort メッセージ：`[skia] "validate_backend_texture failed due to no supported rendering path for the selected format and colorType"`
- つまり起動直後のシェーダキャッシュ事前生成で、パンチホール用レイヤーの描画先テクスチャを Adreno（Android 13 世代 blob）の GL ドライバが作れず、SF が起動のたびに死んでいた。SF が画面を引き継がないため、ブートローダの Mi ロゴが表示され続けるのが「ロゴ止まり」の正体
- 色域・HDR・カラーマネジメントの無効化や UBWC 無効化では回避できなかった（primeCache は固定のテスト構成を描くため）
- **対策：`debug.renderengine.backend=skiavk`（Vulkan）**。Vulkan 側の検証経路では同フォーマットが通り、SF が生存した（試行5）

## 原因2：system_server が Gatekeeper 不在で落ちる（対処済み・検証は次回）

- 試行5のログ：`java.lang.IllegalStateException: Gatekeeper service not available`（SystemServer.startOtherServices 内）→ system_server が DropBox に `system_server_crash` を残して再起動ループ
- hwservicemanager 側：`android.hardware.gatekeeper@1.0::IGatekeeper/default` が未登録で、遅延起動も「service is not installed」で失敗
- 実体確認：gatekeeper のサービス本体・rc・VINTF マニフェストはビルド済み vendor に**存在した**が、本体が dlopen する**実装ライブラリ `android.hardware.gatekeeper@1.0-impl-qti.so`（lib/hw・lib64/hw）が欠落**していた
- さらに洗い出すと、**lib/hw と lib64/hw の実装ライブラリ合計61件**が同条件で欠落していた（GNSS、指紋の `fingerprint.default.so`、health、boot、memtrack、IR、soundtrigger、Bluetooth audio、Xiaomi の misys / micharge / displayfeature / touchfeature 等）。一覧は tools/missing-impl-libs.txt
- 原因はツリーの `proprietary-files.txt` にこれらのエントリが無いこと（純正ダンプには全て存在する）
- 暫定対策：純正ダンプから61件を vendor イメージへ直接注入（0644、SELinux ラベルは周囲に合わせて `vendor_file`）
- **恒久対策（未実施）**：proprietary-files.txt へ61件を追加し、blob を再生成する。ツリー変更のため本人の指示待ち

## 原因3：SELinux ラベルの一括変更で Vulkan ドライバを潰した（作業ミス・対処済み）

- 試行6の後退は、注入時に SELinux ラベルを lib/hw・lib64/hw の全ファイルへ一括で `vendor_file` に付け替えたことが原因
- 元のイメージでは以下の **10ファイルだけが `same_process_hal_file`** で、これを潰すと他プロセス（SF 等）から読み込めなくなる：
  - `vulkan.adreno.so`（Vulkan ドライバ本体）→ SF が "Could not initialize Vulkan RenderEngine!" で死んだ直接原因
  - `android.hardware.graphics.mapper@3.0-impl-qti-display.so` / `@4.0-impl-qti-display.so`
  - `android.hidl.memory@1.0-impl.so`
  - `gralloc.default.so`
  - （各 lib / lib64 の計10件）
- 教訓：**ラベルは元のイメージと diff を取ってから触る**。ラベルは NUL 終端の xattr（`security.selinux`）で格納されている点も含め、既存ファイルの変更は最小限にする
- 対処：TF 原本から作り直した vendor-test2.img では、注入61件にだけラベルを設定し、same_process の10件が保持されていることを検証済み

## vendor イメージへの変更内容（vendor-test2.img、試行7用）

TF 版 vendor.img を +64MB 拡張したものに、以下だけを加えた：

- build.prop のプロパティ変更：
  - `ro.surface_flinger.has_HDR_display=false`
  - `ro.surface_flinger.has_wide_color_display=false`
  - `ro.surface_flinger.use_color_management=false`
  - `ro.surface_flinger.protected_contents=false`
  - `vendor.gralloc.disable_ubwc=1`（ツリー既定は 0）
  - `debug.renderengine.backend=skiavk` を追加
- 実装ライブラリ61件の注入（tools/missing-impl-libs.txt）
- あわせて vbmeta_a は `--disable-verity --disable-verification` で焼き直し済み（編集済み vendor をマウントさせるため）。最終構成が決まったら原状回復するか判断する

## 残っている既知の問題

- **指紋 HAL（AIDL fingerprint）がコンストラクタで abort**（"unimplemented fingerprint behavior"）。ツリー側の AIDL 実装が想定するセンサー設定プロパティが不足している疑い。純正は HIDL fingerprint@2.1-service＋`fingerprint.default.so`（今回注入済み）構成。起動が通ったら指紋テストで再確認する
- **システム起動中に adb が列挙されない**。USB HAL 自体は動作している（試行5ログで UsbPortManager の動作を確認）。adbd の起動条件か USB ガジェット構成の問題として残っている
- fs_mgr が system_b を /postinstall へマウントしようとして失敗を繰り返す（ノイズの可能性が高いが未確定）
- カメラの一部機能（プレビュー画像データ取得、mialgocontrol の旧 piex API）はビルド時の判断どおり動かない可能性がある（docs/vendor-fixes.md の 11・12 参照）

## 次の一手

1. 帰宅時に `set_active a` → vendor-test2.img を vendor_a へ焼く → 起動試行7
2. 起動したら合格ライン5点（起動・Wi-Fi・カメラ・指紋・通信）をテスト
3. 恒久対策の判断：proprietary-files.txt への61件追加＋再ビルド／SF の Vulkan 固定をツリーへ取り込むか
