# iPod touch 5 (N78AP) purple-mode boot package

> ## ⚠️ UNTESTED / 未在真机上测试
>
> 这份包**还没有在真实的 iPod touch 5 上跑通过**。`iBSS.n78ap.patched` / `iBEC.n78ap.patched.img3` 是按 iPad mini 1 参考包逐字节对照、用 N78 6.0 原版加同款补丁得到的；`diag-N78.img3` 是从 iPod touch 5（N78AP）10A219 工厂系统里抽出的 N78 专用诊断镜像。镜像本身是 N78 的，但整条 N78 链**没有在真机上验证过**。先备份 SysCfg，别拿没法恢复的机器当第一台试验机。

This package is a first adaptation of the iPad mini 1 (`iPad2,5` / `P105AP`) purple-mode boot chain to the iPod touch 5 (`iPod5,1` / `N78AP`). Both use the same `S5L8942` (A5R2) SoC.

- 完整原理（diags、`go` 补丁、P105 → N78 补丁表）：[PRINCIPLE.md](PRINCIPLE.md)
- 脱敏的来源与推导记录：[PROVENANCE.md](PROVENANCE.md)
- `diag-N78.img3` 镜像分析（Anbu / GreatDane / EFI 模块）：[DIAG_ANALYSIS.md](DIAG_ANALYSIS.md)

## Files

| File | Size | SHA-256 |
|---|---:|---|
| `iBSS.n78ap.patched` | 69,632 | `6257217f5563842f482d1da2d8095587d3ef50926828d20ee13041da399a0a94` |
| `iBEC.n78ap.patched.img3` | 276,760 | `b8237311862c26fefe15e4b4c3472201657d52e75b810c66a14f4c6bb7917e09` |
| `diag-N78.img3` | 2,031,680 | `1694da109a2f9f727c4957dabe8f831964d382c61924899290dbd4a6fa0eeb27` |

## What was changed

Reference package: the iPad mini 1 package inside `purpleSLIVER.app` (used for the iBSS/iBEC patch comparison):

- iBSS: `Master/newipwndfu/gdyskdhhfdgddas`
- iBEC: `Master/kdsfhsddsajf/hfilusasjfusdds`
- diag: `Master/kdsfhsddsajf/difugufjfjjsrqlda`

The reference iBSS and iBEC were compared with the decrypted stock iOS 6.0 (10A406) images for `iPad2,5`. The reference images are the stock images with these patches:

- iBSS: `ff f7 a0 fd` -> `00 20 18 60`
- iBEC: `movs r0,#0` -> `movs r0,#5`
- iBEC: `ff f7 42 fc` -> `00 20 18 60`
- iBEC: `05 f0 74 fb` -> `01 20 01 20`
- the two KBAG elements were removed from the iBEC IMG3 (its DATA is decrypted).

The same transformations were applied to the stock iPod touch 5 iOS 6.0 (10A406) iBSS/iBEC:

- iBSS patch offset: `0x60ec`
- iBEC first patch offset: `0x1a780`
- iBEC `movs r0,#0` -> `movs r0,#5` at `0x10bc`
- iBEC second patch offset: `0x1b148`
- KBAG elements removed and IMG3 header sizes/SHSH offset rebuilt.

iOS 6.0 (10A406) N78 firmware keys used for decryption are from The Apple Wiki: https://theapplewiki.com/wiki/Keys:Sundance_10A406_(iPod5,1)

The build method was validated by reconstructing the P105 reference iBSS and iBEC from the stock iOS 6.0 P105 images; both reconstructions matched the files in `purpleSLIVER.app` byte-for-byte.

**N78 diag:** the earlier first build borrowed the iPad mini 1 diag. It has now been replaced with `diag-N78.img3` (2,031,680 bytes), extracted from an iPod touch 5 (N78AP) 10A219 factory/NonUI OS at `AppleInternal/Diags/bin/diag-N78.img3`. It is a GreatDane N78diag build (`N78_osxGreatDane6B05498k` / `N78_osxAnbu1A0248l`) with `ISP\N78` resources. See [DIAG_ANALYSIS.md](DIAG_ANALYSIS.md).

**Test status:** the complete N78 package is **untested on real iPod touch 5 hardware**. A separate test of the iPad 3 (j1ap) purple flow with the images from `purpleSLIVER.app` reached the purple screen, but that did not use these N78 images and is not a test of this package.

## Requirements

- macOS (the bundled `ipwndfu` / `irecovery2` are macOS binaries).
- Python 2.7 at `/usr/local/bin/python` and the libusb setup that was already used to run `purpleSLIVER.app`'s A5 flow. The `ipwndfu` runtime and its libusb bottles are now included under `tools/newipwndfu/`.
- An Arduino Uno + USB Host Shield with checkm8-a5 firmware, or an equivalent pwned-DFU setup (Pico/checkm8-a5).
- A DCSD / purple engineering cable for the serial SysCfg step.
- A device you own, and a backup of its current SysCfg.

The standalone script does not launch or require `purpleSLIVER.app`; the helper binaries are bundled in `tools/`.

## Usage — option A: shell script (standalone)

1. Put the device into **pwned DFU** with checkm8-a5. Its USB ID should contain `PWND:[CHECKM8]`.
2. Copy this whole folder to the Mac and run:

   ```bash
   chmod +x run_n78_purple.sh
   ./run_n78_purple.sh
   ```

3. The script sends iBSS, then iBEC. After iBEC it asks you to **disconnect, wait 5 seconds, reconnect**, then press Enter. It sends `diag-N78.img3` and runs `go` in the recovery shell.
4. Success is a solid purple/blue/yellow screen within 5-10 seconds. If it stays black or goes back to DFU/recovery, report the step where it failed.

## Usage — option B: patched app copy (optional, still needs the app)

`make_purpleSLIVER_n78.sh` creates a copy of the app (for example at `~/Applications/purpleSLIVER-n78.app`) and replaces the three files used by the app's "iPad mini 1" A5 flow with the N78 files (including `diag-N78.img3`). The original app is not modified. Open the copy, select the A5 / iPad mini 1 flow, and follow its iBSS / iBEC / purple buttons. Keep in mind that the copy will no longer boot an actual iPad mini 1 with that flow. This option is only for continuing to use the original app's GUI buttons.

## After purple mode

1. Switch to the DCSD / engineering cable.
2. Use a serial terminal at **9600 8N1** (the same settings MagicCFG-Windows uses) or use MagicCFG / 万隆助手's serial SysCfg functions.
3. **Back up first:** read and save `syscfg list`, `syscfg print SrNm`, `syscfg print WMac`, `syscfg print BMac`, etc.
4. To change the serial number:

   ```text
   syscfg add SrNm <new serial>
   ```

5. Read it back with `syscfg print SrNm`, then reboot and verify. Only use a serial that corresponds to your own repaired device (for example the number on your replacement housing). Do not use this on a device you do not own, and do not use it to remove an activation lock.

**Watchdog:** in the related iPad 3 purple test the diag session reset after about five minutes and returned to iOS. Have the DCSD cable and serial terminal ready **before** starting; enter the SysCfg commands promptly, and treat the purple mode as temporary.

## If it does not work

Please report:

- whether iBSS sent successfully;
- whether iBEC sent successfully;
- whether the device re-enumerated after iBEC;
- whether sending `diag-N78.img3` produced any colored screen;
- the exact error from `ipwndfu` / `irecovery2`.

If the N78 chain fails, include the exact step, whether the device re-enumerated after iBEC, and whether it displayed a colored screen or reset.

## License / 许可

本仓库里的原创脚本、说明和补丁笔记使用 **MIT License**（见 [LICENSE](LICENSE)）。MIT 允许商用、修改、再分发，保留版权和许可声明即可。

第三方组件（如 `tools/newipwndfu` 里的 GPLv3 ipwndfu、预编译的 `irecovery2`、Apple 固件）仍归各自的原许可 / 权利人，详见 [NOTICE.md](NOTICE.md)。
