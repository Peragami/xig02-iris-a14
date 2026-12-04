# ダンプ解析リファレンス（2026-12-04）

アンロック直後の全パーティションダンプ（78イメージ、SHA-256 全数照合済み）から読み取った確定情報。モジュール監査の詳細は本書末尾と `kernel-23-fix.md` 発見3を参照。

## 絶対に触らないパーティション
| パーティション | サイズ | 理由 |
|---|---|---|
| persist (+persistbak) | 64MiB | センサー校正・個体データ。破壊すると復旧不能 |
| modemst1 / modemst2 / fsg / fsc / fsgall | 各3MiB | モデム個体データ（IMEI・RF校正） |
| frp | 512KiB | Factory Reset Protection |
| metadata | 16MiB | 暗号化メタデータ。壊すと userdata 復号不可 |
| misc | 1MiB | 起動制御（BCB） |
| secdata / storsec / keystore / devinfo / uefivarstore | 小 | セキュリティ・端末情報系 |
| xbl/tz/abl/devcfg/hyp/rpm/qupfw/keymaster 等の両スロットFW | — | ARB（anti=1）抵触回避のため原則触らない |

作業対象は原則 boot / vendor_boot / dtbo / vbmeta / super 内論理パーティションのみ。

## super 論理パーティション（LPメタデータ実測）
- グループ：`qti_dynamic_partitions_a`（上限 9,122,611,200 バイト＝8.496GiB）、`default`、`cow`
- system_a 1,345,921,024／product_a 4,227,399,680／vendor_a 1,298,255,872／system_ext_a 805,842,944／odm_a 1,355,776／mi_ext_a 282,624
- COW パーティション（system_a-cow 1,235,042,304、system_ext_a-cow 209,190,912）が残存＝失敗した .26 OTA のスナップショット痕跡
- super 物理 9,126,805,504。LP：metadata_max_size=65536、slots=3、logical_block=4096、LP v10.2（テーブル記述子はヘッダ+80バイトから）

## ファームウェア版数
- モデム：MPSS.HI.4.0.5-00589.1-MANNAR_GEN_PACK-1
- XBL：2024-04-09 ビルド（カーネル・vendor と同日）
- vendor：V14.0.23.0.TKRJPKD、fingerprint `Redmi/iris/iris:11/RKQ1.210825.002/V14.0.23.0.TKRJPKD`、vendor SPL 2024-04-01、first_api_level=30、board platform=holi
- system（MIUI）：TKQ1.220905.001 / SDK 33

## ハードウェア部品
- パネル：Novatek NT36672E、FHD+。DTBO 内に 60/120/144Hz の各ビデオモード定義あり（実機適用モードは未確認）
- 指紋：FPC1020（Fingerprint Cards）
- カメラ：メイン S5KGM1ST（Samsung 48MP）、フロント OV8856（8MP）、サブ GC02M1B / OV02B10（各2MP）
- オーディオコーデック：WCD937x / WCD938x
- 充電：PM7250B 内蔵 SMB5 ＋ SMB1390 / SMB1396
- NFC：SN100 系

## AVB（純正 vbmeta_b）
- SHA256_RSA2048、rollback_index=0、flags=0、avbtool 1.2.0
- 記述子：HASH×1、PROP×16、CHAIN×3、HASHTREE×3。チェーン先に vbmeta_system が含まれる（文字列で確認）

## モジュール監査（2026-12-04）
- ramdisk 42本＋vendor_dlkm 202本の全数で module_layout の CRC がカーネルと不一致 → 照合スキップなしでは全滅。fix3 の libmodprobe/init パッチが必須かつ十分条件の見込み
- vermagic は全本共通 `5.4.233-g00e5f082d2b8 SMP preempt mod_unload modversions aarch64`
- 純正 ramdisk の modules.load と fix3 の生成リストは並びまで一致。`_qcom_scm.ko` 表記も純正仕様
- 純正 vendor と fix3 vendor の差分890件は大半が想定内（odex/vdex、診断ツール、旧HIDL→AIDL置換）。ファームウェア欠落は evass-lt.b01 と wigig.ini のみ
- カメラの piex 系シンボル：mialgocontrol の依存先 libdepthcomputation.so は fix3 に収録済み
