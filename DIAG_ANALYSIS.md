# `diag-N78.img3` 分析：真正的 N78 工厂诊断镜像

分析对象：[`diag-N78.img3`](diag-N78.img3)，2,031,680 字节，SHA-256 `1694da109a2f9f727c4957dabe8f831964d382c61924899290dbd4a6fa0eeb27`。

> 状态：**这个 N78 包还没有在真实 iPod touch 5 上测试过**。下面的内容是对镜像本身的分析；镜像内的版本字符串和资源路径都指向 N78，但实机兼容性仍需验证。

## 先说结论

- 这是 Apple 内部的 **iPad touch 5（N78AP / iPod5,1）工厂诊断固件**，不是最初借用的 iPad mini 1（P105）diag。
- 外层是 IMG3 的 `diag` 镜像；内部是 **UEFI FFS1 固件卷**，包含 **Anbu**（EFI 引导环境）和 **GreatDane**（诊断套件）两套代码。
- 171 个 FFS 文件：166 个 DRIVER、1 个 APPLICATION（`DiagShell`）、1 个 DXE_CORE、1 个 PEI_CORE、1 个 SECURITY_CORE，另有 1 个填充文件。
- 里面确实有 `TestSystemConfig` 的 `syscfg` 命令，以及 `Read/Write serial number`、`TestAbout` 的 `SrNm:` 读取逻辑。
- 来源版本标记：`N78_osxAnbu1A0248l`、`N78_osxGreatDane6B05498k`；源码路径：`anbu_n78_osx_75`、`greatdane_n78_osx_64`、`N78diag`。
- 它来自用户提供的 **10A219 工厂/NonUI 系统包**（`AppleInternal/Diags/bin/diag-N78.img3`；`.normalHash` 里记录的源路径含 `FactoryLLDiagsExtras_N78-1214~3`）。

## 1. 外层容器

| 字段 / 元素 | 值 |
|---|---|
| magic | `3gmI`（小端 `IMG3`） |
| full_size | 2,031,680（`0x1f0040`） |
| data_size | 2,031,660 |
| type | `diag` |
| 元素 | `TYPE`（4 字节）+ `DATA`（2,031,616 字节 = `0x1f0000`） |
| KBAG / SHSH / CERT | 都没有 |
| DATA 起点 | 文件偏移 `0x40` |

外层没有加密的 KBAG，没有 SHSH 或 CERT。它是一枚未个性化的 `diag` 镜像，可以由补过签名/跳转检查的 iBEC 通过 recovery shell 加载。

DATA 开头（`0x40`）是 ARM 异常向量表；EFI 固件卷从文件偏移 **`0x140`** 开始：

| 项 | 值 |
|---|---|
| `_FVH` 签名 | 文件偏移 `0x168` |
| 文件系统 GUID | `7a9354d9-0468-444a-81ce-0bf617d890df`（FFS1） |
| FvLength | `0x1eff00` |
| 范围 | 文件 `0x140` 到文件尾 `0x1f0040` |

## 2. 模块组成

| 文件类型 | 数量 | 说明 |
|---|---:|---|
| DRIVER (`0x07`) | 166 | 各类驱动和 `Test*.macho` |
| APPLICATION (`0x09`) | 1 | `DiagShell.macho`（索引 15，解压后 132,292 字节） |
| DXE_CORE (`0x05`) | 1 | `DxeMain.macho`（索引 87） |
| PEI_CORE (`0x04`) | 1 | `PreEfi.macho`（索引 95，未压缩） |
| SECURITY_CORE (`0x03`) | 1 | 尾部（索引 170），未压缩的 TE 镜像 |
| FFS padding (`0xF0`) | 1 | 填充 |

- 170 个实际 EFI 模块，加 1 个填充文件，共 171 个 FFS 文件。
- 其中 168 个模块是 Tiano 压缩的；`PreEfi` 和尾部 SECURITY_CORE 没有压缩。
- 解压后是 ARM PE32 / TE 镜像，`.debug` 里保留了 Apple 构建机源码路径。例：

  ```text
  /Users/build/archive/greatdane_n78_osx_64/src/diagnostics/BuildResults/N78diag/release/diag/ARM/DiagShell.macho
  /Users/build/archive/anbu_n78_osx_75/src/BuildResults/N78diag/release/bootloader/ARM/DxeMain.macho
  ```

- 版本/组件字符串里能找到 `GreatDane` 的 `N78_osxGreatDane6B05498k`，Anbu 的 `N78_osxAnbu1A0248l`。

## 3. SysCfg 命令

解压后的关键模块：

- `TestSystemConfig.macho`（索引 32）：`syscfg` 命令实现。帮助串为：

  ```text
  Usage: syscfg [init | add | print | list | type] <Key> <value1> <value2> ...; System Config
  ```

  还能看到 `Read/Write serial number` 等提示。
- `TestAbout.macho`（索引 34）：`SrNm:` / `SrNm NotFound!`。
- `SystemConfig.macho`（索引 138）：SystemConfig 驱动，含 `Error installing Syscfg`、`Avail space (as reported by syscfg) = %u` 等字符串。
- `DiagShell.macho`（索引 15）：诊断 shell。
- `DiagUI.macho`（索引 37）：诊断 UI；含 `iPod Diagnostics` 字样。
- 还有 `TestVersion`、`TestBurnIn`、`TestALS`、`TestLCDDisplay`、`TestDirectMemoryRW`、`TestSystemConfig` 等测试模块。
- `ImageProcessorDriver.macho`（索引 164）里的 ISP 资源路径已经是：

  ```text
  nandfs:\AppleInternal\Diags\ISP\N78\...
  ```

这些内容证明它是一枚带 SysCfg/串口诊断能力的 N78 工厂 diag，而不是简单的引导镜像。

## 4. 与之前的 P105 diag 对比

初版包借用了 `purpleSLIVER.app` 里的 iPad mini 1 P105 diag（3,145,792 字节，Anbu 2012-09-14 / GreatDane 2012-09-14，P105diag 构建）。后来从用户提供的 10A219 工厂系统中找到了这枚 N78 diag，现已替换掉 P105。

- P105 diag：185 个 FFS 文件、P105 资源路径、P105diag 构建。
- N78 diag：171 个 FFS 文件、N78 版本标记、`ISP\N78` 路径、N78diag 构建。
- N78 包里不再包含 P105 diag。

## 5. 来源与测试状态

- 用户提供了 `Sundance10A219.iPodtouchFactoryOS.dmg` 工厂/NonUI 包；其中 `AppleInternal/Diags/bin/diag-N78.img3` 就是本文件。相同的 10A219 dump 页面也由 ApplIntrnl 公开列出：[6.0_10A219_NonUI_N78AP_PROTO1](https://applintrnl.app/dumps/iOS/6.x/6.0_10A219_NonUI_N78AP_PROTO1)。
- `.normalHash` 文本中的源路径是：

  ```text
  SHA1(/BinaryCache/FactoryLLDiagsExtras_N78/FactoryLLDiagsExtras_N78-1214~3/Root/AppleInternal/Diags/bin/diag-N78.img3)= ...
  ```

- 文件时间戳是 2012-01-15，和 `Sundance 10A219` 的工厂构建时间线对应。
- **未在真实 iPod touch 5 上验证**：这个包只做了镜像级分析；没有在 T5 真机上跑过整条链。
- 另有一个独立的相关测试（不验证 N78 镜像本身）：2026-12-25 用 `purpleSLIVER.app` 自带的 iPad 3 / j1ap 的 iBSS、iBEC、diag，在真实 iPad 3（iPad3,1 / j1ap）上成功进入了紫屏。它验证了“iBSS → iBEC → 发送 diag → `go`”这条通用流程，但不是对 `diag-N78.img3` 或本包 N78 iBSS/iBEC 的测试。

## 6. 我是怎么拆的（可复核）

1. 读 IMG3 头，确认 type 为 `diag`，DATA 位于文件偏移 `0x40`，长度 `0x1f0000`。
2. 在 DATA 中定位 EFI 固件卷：文件偏移 `0x140` 有 FFS1 GUID 和 `_FVH`。
3. 用 FFS1 文件头枚举出 171 个 FFS 文件。
4. 对压缩模块，在 file body 偏移 `0x10` 处用 Tiano 解压（`uefi_firmware.efi_compressor.TianoDecompress`），得到 EFI section / ARM PE32 模块；未压缩的 `PreEfi` 和 SECURITY_CORE 直接读取。
5. 对解压后的模块做字符串和 PE/路径检索，确认 `DiagShell`、`TestSystemConfig`、`TestAbout`、`ISP\N78` 以及 Anbu/GreatDane 版本标记。

参考资料：

- NyanSatan, [Booting diags from iBoot recovery shell](https://nyansatan.github.io/boot-diags/)
- The Apple Wiki, [Sundance 10A219](https://theapplewiki.com/wiki/Sundance_10A219)
- ApplIntrnl, [6.0_10A219_NonUI_N78AP_PROTO1](https://applintrnl.app/dumps/iOS/6.x/6.0_10A219_NonUI_N78AP_PROTO1)
- Raccoon Security, [Играем с огнем: запускаем произвольный код на девелоперском iPhone 7](https://habr.com/ru/company/ntc-vulkan/blog/482032/)（公开 D10 diag 的同架构分析）
