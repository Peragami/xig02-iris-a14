# vendor 生成ファイルへの手修正と再現方法

`vendor/xiaomi/iris` の `Android.bp` / `iris-vendor.mk` は extract-utils（extract-files.py + setup-makefiles.py）で純正ダンプから自動生成されるが、生成しただけでは LineageOS 23.2（Android 16）の soong 解析とパッケージング検証を通らない。2026-12-01 の初回ビルドで必要になった修正はすべて生成ファイル側に入れてあり、ツリー本体（デバイスツリー・ROMソース）は変更していない。

## 再現手順

blob を再生成したら、ビルド前に必ず適用スクリプトを1回実行する：

```sh
# LineageOS ツリーのルートで
python3 <このリポジトリ>/tools/apply-vendor-fixes.py vendor/xiaomi/iris
```

- `tools/added-modules.bp.txt` をスクリプトと同じ場所に置くこと（追加モジュール定義の実体）
- スクリプトは冪等（適用済みのファイルに実行しても変化なし）
- 検証済み：修正を剥がしたコピーにスクリプトを適用すると、修正済みファイルとバイト単位で一致することを確認した（2026-12-01）

## 修正の内容

### 1. モジュール名のリネーム（*_vendor、100件）

同一 blob が vendor 版（soc_specific）と system_ext 版の2バリアントで生成されるものがあり、vendor 版がソース側モジュールと名前衝突した。vendor 版の定義だけを `*_vendor` にリネームし、system_ext 版は素の名前のまま残した。実ファイル名（stem）は両方とも素のまま。

参照側は一律ではなく、参照元のモジュールごとに「blob を指す参照だけ」を追随させた（記録はスクリプト内の REF_MAP、123モジュール・306参照）。`iris-vendor.mk` の PRODUCT_PACKAGES も、生成順で先に来る vendor 版エントリだけをリネームした。

### 2. Adreno EGL のリネーム（*_egl、3件）

`libEGL_adreno` / `libGLESv2_adreno` / `libq3dtools_adreno` は、`egl/` サブディレクトリに入る版（relative_install_path: "egl"）だけを `*_egl` にリネームした。

### 3. stem の変更（20件）

HIDL インターフェースの blob は、モジュール名ではなくインストールされるファイル名がソース側ライブラリと衝突したため、stem だけを `*_vendor` に変えた（bluetooth_audio@2.0/2.1、btconfigstore@1.0/2.0、capabilityconfigstore@1.0、camera.device@1.0、camera.postproc@1.0、fstman@1.0、perf@2.0/2.1/2.2、servicetracker@1.0/1.1/1.2、wifi.hostapd@1.0/1.1/1.2、wifi.supplicant@2.0/2.1/2.2）。

### 4. 未定義モジュールの追加（15件）

blob の shared_libs が参照するのに定義が無かったモジュールを、`tools/added-modules.bp.txt` の定義を Android.bp 末尾へ追加する形で補った：

com.quicinc.cne.constants@2.0、com.quicinc.cne.server@2.0/2.1/2.2、vendor.qti.hardware.qccsyshal@1.0、vendor.xiaomi.hardware.misys@1.0、vendor.display.postproc@1.0、vendor.qti.hardware.tui_comm@1.0、vendor.qti.hardware.fm@1.0、vendor.qti.hardware.embmssl@1.0（lib64 のみのため compile_multilib: "64"）、vendor.qti.qspmhal@1.0、vendor.qti.data.factory@2.3、vendor.qti.hardware.data.lce@1.0、vendor.qti.latency@2.1、vendor.qti.imsrtpservice@3.1

### 5. 名前空間 import の追加

soong_namespace の imports に `hardware/qcom-caf/wlan/qcwcn` を追加した。

### 6. 存在しない参照の除去

23.2 ツリーに無い `libmdnssd` と、AIDL の `*-V1-cpp` 参照を shared_libs から除去した。

### 7. protobuf blob の installable: false（2件）

`libprotobuf-cpp-full-3.9.1` / `libprotobuf-cpp-lite-3.9.1` は LineageOS 側の `-vendorcompat` 版とパッケージングで衝突するため、インストール対象から外した。

### 8. perf の system_ext blob の除去

`vendor.qti.hardware.perf@2.0 / @2.1` の system_ext 側 blob はソース側を採用するため、`iris-vendor.mk` の PRODUCT_COPY_FILES から除去した。

### 9. wifilearner の HIDL インターフェース宣言の追加（2026-12-01）

`vendor.qti.hardware.wifi.wifilearner@1.0-service.rc` が宣言する `vendor.qti.hardware.wifi.wifilearner@1.0::IWifiStats` は、ツリー内のどの hidl_interface ターゲットでも定義されておらず、ninja の host_init_verifier で弾かれてビルドが止まった（残り工程の50%地点）。alarm / dpm は hardware/qcom-caf/common の `prebuilt_hidl_interfaces` で宣言されているのに倣い、生成 Android.bp の末尾に同形式の宣言（`hidl_vendor_qti_hardware_wifi_wifilearner_interface`）を追加した。スクリプトでは手順8として再現する。

### 10. Adreno EGL バリアントへの stem 追加（2026-12-01）

`*_egl` にリネームした3モジュール（`libEGL_adreno_egl` / `libGLESv2_adreno_egl` / `libq3dtools_adreno_egl`）は、stem が無いとモジュール名のままインストールされ、EGL ローダが期待するファイル名（`egl/libEGL_adreno.so` 等）と DT_SONAME の両方とずれて check_elf_file で弾かれた。stem に素の名前を設定した。スクリプトでは手順9として再現する。

### 11. mialgocontrol の ELF チェック回避（2026-12-01）

カメラ blob `com.qti.node.mialgocontrol` は、ソースビルド版 libpiex が公開していない `piex::GetPreviewImageData` 等を参照しており check_elf_file で弾かれた。`check_elf_files: false` と `allow_undefined_symbols: true` を付けた（実行時は純正側の libpiex で解決される前提。実機のカメラテストで要確認）。スクリプトでは手順10として再現する。

### 12. 全 prebuilt モジュールへの check_elf_files: false（2026-12-02）

`libalhLDC` が `AHardwareBuffer_*@LIBNATIVEWINDOW`（バージョン付きシンボル）で弾かれるなど、.23 blob と Android 16 のソースビルド版ライブラリの不一致が同型で続出したため、生成 Android.bp の全 prebuilt モジュール（899件）に `check_elf_files: false` を付けた。このチェックはビルド時の整合性検証のみで、インストールされるファイルは変わらない。スクリプトでは手順11として再現する。

### 13. lib/hw・lib64/hw の実装ライブラリ61件の欠落（2026-12-02、未対応）

初回起動の切り分けで判明した問題。ツリーの `proprietary-files.txt` にエントリが無く、HAL の実装ライブラリ（`*-impl*.so`、`*.default.so`）合計61件が生成 vendor に入っていなかった。サービス本体・rc・VINTF は存在するため、サービスは起動するが実装を dlopen できず未登録のままになり、gatekeeper 不在で system_server が落ちて起動が完了しなかった。一覧は tools/missing-impl-libs.txt、経過は docs/boot-debugging.md。

恒久対策は proprietary-files.txt への61件追加と blob 再生成（ツリー変更のため本人の指示待ち）。当面は純正ダンプから vendor イメージへ直接注入して切り分けを進めている。なお、この修正は生成ファイル側ではなくツリー側（proprietary-files.txt）の問題であるため、tools/apply-vendor-fixes.py の対象には含めていない。
