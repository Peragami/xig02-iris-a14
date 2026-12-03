# .23 カーネル統一とモジュール strip 問題（2026-12-03）

2026-12-02 に焼いた ROM が起動しない問題の切り分けで、2つの独立した欠陥が見つかった。どちらも実測（端末読み出し・ハッシュ照合・pstore）で確定したもの。

## 発見1：焼かれていた ROM は計画違反の混成だった

プランBの必須作業「カーネルをダンプ由来の 5.4.233 セットへ差し替える」が、リビングPCでのツリー再生成時に抜け落ちていた。

- 端末の boot_a から読み出したカーネル：**5.4.259-perf-g98b987981a60**（.26 世代。turbo ツリー同梱の prebuilt のまま）
- リビングPCのビルド出力 boot.img でも 5.4.259 を実測
- vendor blob は .23 のまま → 「.26 カーネル ＋ .23 vendor」の混成でビルド・焼きされていた

## 対応1：カーネルセットの差し替え（デバイスツリー側）

材料はすべて実機ダンプ由来（ダンプ実物と照合済み）。再現は `tools/apply-kernel23-fix.sh`。

| 差し替え先 | 内容 |
|---|---|
| `prebuilts/kernel` | .23 Image（5.4.233-perf-g00e5f082d2b8。ダンプ boot_b 内蔵カーネルとバナー一致） |
| `prebuilts/dtb/holi.dtb` | .23 dtb（327,507バイト、sha256 `fbaf28dd…`。ツリー同梱品とはサイズ同一・内容相違） |
| `prebuilts/dtbo.img` | .23 dtbo（sha256 `6ebf3d13…`。ダンプ dtbo_b をヘッダ total_size で切り詰めたものと一致） |
| `prebuilts/modules/*.ko` ＋ `modules.load` | vendor モジュール 202個（load リスト 204エントリ、欠落なし） |
| `prebuilts/ramdisk-modules/*.ko` ＋ `ramdisk-modules.load`（新規） | first-stage モジュール 42個。BoardConfig に `BOARD_VENDOR_RAMDISK_KERNEL_MODULES` / `_LOAD` の配線を追加 |

ramdisk モジュールの配線が必要な理由：.26 カーネルは初期ドライバ内蔵型で、ツリーの vendor ramdisk には .ko が1つも入っていなかった（展開実測）。 .23 カーネルは分離型で、SCM・クロック・UFS 等の必須モジュール 42個が first-stage で必要になる。Image だけの差し替えは不可。

### ビルドと検証（2026-12-03 10:41）

- `lineage-23.2-20261203-UNOFFICIAL-iris.zip`（sha256 `e5f7cf07…`）、BUILD_EXIT=0
- boot.img のカーネル文字列 = 5.4.233 ✓／vendor_boot の dtb = .23 ✓／ramdisk に .ko 42個 ✓／vendor `/lib/modules` = 202個 ✓

## 発見2：first-stage init がモジュールを読めず致命的再起動

同日 11:08 に上記ビルドを焼いたところ、別の失敗になった。

- 症状：Miロゴ2回 → fastboot 落ち。Lineage リカバリも TWRP も開けない（全ブート経路が同じ場所で死ぬ）
- 切り分け：純正 vendor_boot_a（ダンプ、sha256 `aec50488…`）に戻すと TWRP が起動 → 自作 vendor_boot が原因と確定
- pstore の死因（カーネル自体は 2.6 秒まで正常に初期化されていた）：
  - `init: init first stage started!`
  - `init: Failed to insmod '/lib/modules/qmi_helpers.ko' with args '': Exec format error`
  - `init: Failed to load kernel modules` → `InitFatalReboot` → `reboot: Restarting system with command 'bootloader'`
- 比較検証：
  - ステージングした .ko 42個は、ダンプ vendor_boot_b の実物と**全数バイト一致**（42/42、sha256 照合）
  - しかしビルド後の ramdisk 内 .ko は sha256 が変化していた（qmi_helpers.ko：純正 `b06886ea…` → ビルド後 `437d3654…`）。サイズ・BuildID・vermagic は同一で、差分は .symtab 領域以降に散在
  - 中間生成物で特定：`depmod_VENDOR_RAMDISK_intermediates` のコピーは純正のまま、`depmod_vendor_ramdisk_stripped_intermediates` のコピーは変化後 → **ビルドの strip 工程が犯人**
  - vendor.img 側のモジュールも同様に変化していた（adsp_loader_dlkm.ko で実測）。2026-12-02 の test3d 世代で vendor サービスが同時多発死した件にも関与していた可能性がある

## 対応2：モジュール strip の無効化

`device/xiaomi/iris/BoardConfig.mk` へ追加（`tools/apply-kernel23-fix.sh` で再現可能）：

```
BOARD_DO_NOT_STRIP_VENDOR_RAMDISK_MODULES := true
BOARD_DO_NOT_STRIP_VENDOR_KERNEL_RAMDISK_MODULES := true
BOARD_DO_NOT_STRIP_VENDOR_MODULES := true
```

根拠：`build/make/core/Makefile` の depmod ルールは、これらの変数が true のとき stripped ステージングを使わない。

2026-12-03 11:26 に再ビルド開始。完了後は .ko 全数が純正とバイト一致することを検品してから焼く。

## 現在の端末状態（2026-12-03 11:30 時点）

- スロットa：boot_a = TWRP 3.7.0（診断用の一時配置）、vendor_boot_a = 純正 .23（切り分け用に戻したもの）、dtbo_a = .23（対応1のビルド）、vendor_a = 対応1のビルド（strip 済みモジュール＝既知の不良を含む）、system_a = 2026-12-02 ビルド
- スロットb：純正 MIUI のまま無傷。今朝、ブートチェーン4点（boot_b／vendor_boot_b／vbmeta_b／dtbo_b）はダンプと完全一致を実測済み。ただし MIUI 起動自体は Miロゴ → fastboot で失敗する事象があり未解明（pstore は .23/.26 の ramoops 領域差で読めず）
- getvar：current-slot a、slot-retry-count:a = 6、slot-unbootable:a = no、unlocked yes、anti 1

## 次の手順

1. strip 無効化ビルドの検品（.ko バイト一致、カーネル 5.4.233）
2. vendor_boot と vendor の新イメージをノートPCへ転送
3. vendor_boot_a を焼き、boot_a の TWRP が自作 vendor_boot で開くか先行確認（first-stage 通過テスト）
4. boot_a に boot_k23 を戻して焼き、システム起動テスト（合格ライン：起動・Wi-Fi・カメラ・指紋・通信の5点）
