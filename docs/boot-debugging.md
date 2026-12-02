# 初回起動の切り分け記録（2026-12-02）

初回焼き（docs/first-flash.md）後の起動失敗を、ログに基づいて切り分けた記録。結論から言うと、起動を阻んでいたのは単一の原因ではなく、**世代差に起因する3つの独立した問題**だった。うち2つは対処済み、1つは作業ミスの後始末で、次回試行用のイメージは準備完了している。

## 現在の状態（2026-12-02 14:50 時点）

- 端末は **Lineage リカバリで待機中**（slot a に test3c、slot b の純正 MIUI は無傷）。試行11回目（test3c）も Mi ロゴ止まり
- **vendor-test3d.img**（test3c＋build.prop の5行を test2 の値へ変更）を作成済み。SHA-256 `dd27c1a2575e3dda9a71b4ea77ed73a678a9ed9351f3170f591c11cfa42a4fcc`、リビングPCに配置。**未焼き**（ノートPCへの転送は途中で中断）
- 結論が更新された：test2（起動）と test3c（停止）の**イメージ全体の差分は build.prop の5行だけ**と全比較で確定した。原因4（ラベル）・原因5（権限）は真因ではなかった（後述の訂正を参照）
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
| 7 | **vendor-test2**（色管理OFF＋UBWC無効＋skiavk＋注入61件・ラベル保持確認済み） | **システム起動完了**（MTP認識）だが**画面は真っ黒** | SF・フレームワークに致命的エラーなし。DisplayInfo は 1080×2400・90Hz で正常認識、明るさ 0.26 への指令あり、bootanimation 再生中。不具合は SDM→DRM present／明るさ配送の「最後の表示経路」だけに絞り込めた |
| 8 | #7と同構成で再起動しログ取得 | 同上 | #7の所見を裏付け（新規の致命的エラーなし） |
| 9 | **vendor-test3**（純正プロパティ＋skiavk＋注入61件。test2のプロパティ変更を全て取り消し） | Miロゴで静止 | keymaster@4.0 の遅延起動失敗が反復し序盤で停滞。SF のログ自体が無い。注入61件の **SELinux ラベル欠落**が原因（原因4） |
| 10 | **vendor-test3b**（#9＋ラベル付け直し・読み戻し確認済み） | Miロゴで静止 | keymaster のリトライが pmsg 内に914回。当初は注入ファイルの権限 0640 が真因と判断したが、**この判断は誤りだった**（原因5の訂正を参照）。/data/misc 欠落の所見もこの回から出ていた |
| 11 | **vendor-test3c**（#10＋権限を 0644 に修正。本人が焼いた） | Miロゴで静止（ただし adbd が unauthorized で列挙＝adbd は生存） | keymaster リトライ409回＋**/data/misc が無く installd が死亡、system_server は一度も起動せず**。SF のログは皆無で、表示以前の段階で停止。test2 との全比較では差分は build.prop の5行のみ |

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

## 原因4：注入61件の SELinux ラベル欠落（test3、工程ミス）

- 61件の受け渡しに使った tar アーカイブには **SELinux xattr が一切含まれていなかった**（pax xattr ヘッダ 0/66件を検査で確認）
- tar 展開だけではラベルは付かない。test3 では付け直し工程も失敗していた（参照パスの推測ミス、sudo 配下で `os.path.expanduser('~')` が /root に展開される罠）ため、ラベル無しのまま焼かれた
- ラベルが無いファイルを HAL が読めず、keymaster@4.0 の遅延起動が失敗を反復して起動序盤で停滞した
- 教訓：**イメージ編集で注入する場合は、ラベル付け直しと読み戻し確認までを1工程とする**（ビルド工程経由ならラベルは工程側で担保される想定）

## 原因5：注入ファイルの権限が 0640 で HAL が読めない（test3b、真因）

- test3b でラベルを直してもロゴ止まりが再現したため、起動した test2 とイメージを比較した
- 差分は権限だった：**test2 の注入ファイルは 0644、test3 系は 0640**（tar が blob ツリー側のモードを保持していた）
- 0640（root:root）では system 権限で動く HAL サービスが実装ライブラリを読めない。keymaster サービスは注入61件中の **soter 実装（vendor.qti.hardware.soter@1.0-impl）** をリンクするため起動できず、gatekeeper が待ち続け、起動全体がロゴで止まった
- test2 が起動したのは、その作り方では権限が 0644 になっていたため。ラベル（原因4）と権限（原因5）は独立した2つの歯止めで、両方そろわないと HAL が読めない
- 教訓：**注入ファイルは「存在・ラベル・権限」の3点セットで検証する**

## 原因5の訂正：0640 は真因ではなかった（全比較の結果）

- test3c（ラベル＋権限644の両方を修正）でも keymaster のリトライと /data/misc 欠落が再現したため、起動した test2 と test3c を**全ファイル比較**した
- 結果：注入61件は**バイト単位で同一**、SELinux ラベル（vendor_file）・権限（644）も一致。**イメージ全体で異なるのは build.prop の以下の5行だけ**だった
  - `ro.surface_flinger.has_HDR_display`：test2=false／test3c=true
  - `ro.surface_flinger.has_wide_color_display`：false／true
  - `ro.surface_flinger.protected_contents`：false／true
  - `ro.surface_flinger.use_color_management`：false／true
  - `vendor.gralloc.disable_ubwc`：1／0
- つまり test3 系の停止は、この5行のいずれか（または組み合わせ）が引き金になっている。keymaster の停止と /data/misc 欠落は test3 からセットで発生しており、FBE（暗号化）初期化が keymaster 依存であることと整合する
- 教訓：**「直したつもり」の属性は、正常系との全比較で裏を取るまで真因と呼ばない**

## vendor-test3d.img（次回試行用）

- 構成：test3c ＋上記5行を test2 の値へ変更。build.prop が test2 とバイト単位で完全一致することを確認済み（注入61件・ラベル・権限も test2 と同一条件）
- SHA-256：`dd27c1a2575e3dda9a71b4ea77ed73a678a9ed9351f3170f591c11cfa42a4fcc`（1,370,210,304 bytes）
- 狙い：検証済みの差分をゼロにした構成で test2 の「システム起動」を再現できるか確認する。再現すれば、残る課題は表示経路（test2 では画面が真っ黒だった）のみになる

## vendor-test3c.img（試行11で使用）

- 構成：TF 原本＋純正プロパティ（test2 の色管理OFF／UBWC変更は取り消し）＋`debug.renderengine.backend=skiavk` のみ追加＋注入61件（ラベル `vendor_file` 付与・権限 0644、どちらも読み戻し確認済み）
- SHA-256：`44f4c61dd5ffb8437e2080f3cbc918c8f9a3326f29eb68137f5713843c56c201`（1,370,210,304 bytes）
- 狙い：test2 から表示系プロパティ変更を除いた最小構成で、①起動が通るか、②画面が点くか（test2 のプロパティ変更が表示不良の原因だったか）を切り分ける
- 転送時の事故：生成スクリプトの参照先が1か所だけ旧版（test3b）のまま残り、test3b を再送した。**焼く前のハッシュ照合で食い止め、誤ったイメージは焼いていない**。今後は焼く直前のハッシュ確認を必須の歯止めとする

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

1. vendor-test3d.img の試行（焼く直前に SHA-256 が `dd27c1a2…` で始まることを必ず確認）。止まった場合は2分で見切ってリカバリからログを即回収する（リングバッファの上書き防止）
2. 起動したら合格ライン5点（起動・Wi-Fi・カメラ・指紋・通信）をテスト。画面が真っ黒なままなら表示経路の切り分け（フラッシュライトで映像の有無を確認）を先に行う
3. test3d で起動が再現したら、5行のうちどれが test3 系停止の引き金だったかを切り分ける（色管理系か UBWC か）
4. 恒久対策の判断：proprietary-files.txt への61件追加＋再ビルド／SF の Vulkan 固定と、表示・起動に効いたプロパティ変更のツリー取り込み／指紋 type のデフォルト "side" 化（1行）／vbmeta_a の verity 無効化フラグの原状回復
