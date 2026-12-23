# `diag.p105` 分析：它到底是什么

分析对象：[`diag.p105`](diag.p105)，3,145,792 字节，SHA-256 `4ac6e10fe0550c2829bd221f262973451f310c2ab511dec34a24e35c59672b25`。

## 先说结论

- 它不是普通的「A5 通用 diag」，而是 **Apple 内部的 iPad mini 1（P105AP / iPad2,5）工厂诊断固件**。
- 外层是 IMG3 的 `diag` 镜像；内部是一个 **UEFI 固件卷（FFS1）**，包含 **Anbu**（EFI 引导环境）和 **GreatDane**（诊断套件）两套代码，共 **183 个 EFI 模块**。
- 编译时间是 **2012-09-14**，构建机 `ipod-mac-bld19.apple.com`，构建目标 `P105diag`；比 iPad mini 1 发布早约五周，符合内部 NonUI / 工厂固件的特征。
- 里面有完整的诊断 shell 和硬件测试模块，包括 `DiagShell`、`DiagUI`、`TestSystemConfig`、`TestAbout` 等；`syscfg` 命令和 `SrNm` 读取能力确实在里面。
- **它仍然是 P105 构建**。虽然 Anbu 的通用设备表和少数板级驱动里能看到 N78 的名字，但没有发现 N78 专用的 diag 资源；它能不能在 iPod touch 5 上跑完整个启动链，仍然只能看真机测试结果。

## 1. 外层：IMG3 容器

| 字段 / 元素 | 值 |
|---|---|
| IMG3 magic | `3gmI`（小端 `IMG3`） |
| full_size | 3,145,792（`0x300040`） |
| data_size | 3,145,772 |
| type | `diag`（`0x64696167`） |
| 元素 | `TYPE`（4 字节）+ `DATA`（3,145,728 字节） |
| KBAG / SHSH / CERT | 都没有 |
| DATA 起点 | 文件偏移 `0x40` |

也就是说：外层没有 KBAG、没有 SHSH、没有签名证书，未被个性化；它不是给零售 iOS 用的签名镜像。`DATA` 里才是 EFI 诊断环境，里面的模块按 Apple 的 EFI section 格式压缩。

## 2. 内部：Anbu + GreatDane 的 EFI 诊断卷

DATA 开头（文件偏移 `0x40` 起）先是一个很小的 ARM 头，其中有两行完整的构建版本字符串：

```text
文件 0x70：
Anbu P105_osxAnbu1A0215ak 1A0215ak EFI BuildEng
build@ipod-mac-bld19.apple.com 2012/09/14 11:16:11 CL292242

文件 0xE0：
GreatDane P105_osxGreatDane5D05281aj 5D05281aj Diags BuildEng
build@ipod-mac-bld19.apple.com 2012/09/14 11:34:25 CL34274
```

从文件偏移 **`0x440`** 开始是一个 EFI 固件卷：

| 项 | 值 |
|---|---|
| 签名 | `_FVH`（文件偏移 `0x468`） |
| 文件系统 GUID | `7a9354d9-0468-444a-81ce-0bf617d890df`（FFS1 / Framework FFS） |
| FvLength | `0x2ffc00`（3,144,704 字节） |
| 范围 | 文件 `0x440` 至 `0x300040`（正好到文件尾） |
| 文件数 | 185 |
| 其中 EFI 模块 | 183 个（179 个 DRIVER，1 个 APPLICATION，1 个 DXE_CORE，1 个 PEI_CORE，1 个 SECURITY_CORE） |
| 其中填充文件 | 2 个（FFS padding） |
| 解压后模块合计 | 约 4.11 MB |

### 模块组成

| 文件类型 | 数量 | 典型模块 |
|---|---:|---|
| DRIVER | 179 | 各种驱动、诊断 `Test*.macho` |
| APPLICATION | 1 | `DiagShell.macho`（诊断 shell，解压后 173,456 字节） |
| DXE_CORE | 1 | `DxeMain.macho` |
| PEI_CORE | 1 | `PreEfi.macho`（文件偏移 `0x133440` 的 ARM PE） |
| SECURITY_CORE | 1 | 尾部 `0x2fece0` 的未压缩 TE（Terse Executable）模块 |
| FFS padding | 2 | 填充 |

其中 DRIVER、APPLICATION、DXE_CORE 共 181 个模块是 **Tiano 压缩**的；`PreEfi.macho` 和尾部的 SECURITY_CORE 是未压缩的。解压后里面的模块是标准 EFI PE32（ARM，machine `0x1c0`）或 TE 镜像；很多模块的 `.debug` 里保留了 Apple 构建机的源码路径，例如：

```text
/Users/build/archive/greatdane_p105_osx_205/src/diagnostics/BuildResults/P105diag/release/diag/ARM/DiagShell.macho
/Users/build/archive/anbu_p105_osx_218/src/BuildResults/P105diag/release/bootloader/ARM/DxeMain.macho
```

这直接说明了两套项目：

- `anbu_p105_osx_218` —— Anbu，EFI 环境 / bootloader 部分；
- `greatdane_p105_osx_205` —— GreatDane，诊断应用部分。

## 3. 里面确实有 `syscfg` 和改序列号需要的东西

在解压后的模块里找到：

- `DiagShell.macho`（索引 13，类型 APPLICATION）：完整的 EFI 诊断 shell。
- `DiagUI.macho`（索引 41）：诊断 UI；里面有 `GreatDane` / `P105_osxGreatDane5D05281aj` 版本串。
- `TestSystemConfig.macho`（索引 37）：`syscfg` 命令实现，包含：

  ```text
  Usage: syscfg [init | add | print | list | type | delete] <Key> <value1> <value2> ...; System Config
  ```

- `SystemConfig.macho`（索引 152）：SystemConfig 驱动；错误串有 `Error installing Syscfg`、`Avail space (as reported by syscfg) = %u` 等。
- `TestAbout.macho`（索引 38）：`SrNm:` / `SrNm NotFound!`。
- `TestSmokey.macho`（索引 16）：Smokey 测试记录里会读取 `EfiShim.DeviceInfo.SerialNum`，并格式化 `SrNm: %s`。
- `TestVersion.macho`（索引 4）里也有 GreatDane 版本串。
- 还有大量测试模块：`TestBurnIn`、`TestALS`、`TestAbout`、`TestDisplayText`、`TestLCDDisplay`、`TestDirectMemoryRW`、`TestSystemConfig`、`TestPMUIpod` 等。

从公开研究也能对上：Raccoon Security 在 2020 年分析过一块 D10 开发用 iPhone 7 的 `diags.img4`（[Habr 文章 482032](https://habr.com/ru/company/ntc-vulkan/blog/482032/)），里面同样是 UEFI 固件卷，同样有 `DiagShell.macho`、`DiagUI.macho`、`DxeMain.macho`、`Test*.macho`，以及 `syscfg`、`sn`、`i2c`、`uarttx`、`nand` 这类命令。也就是说，我们手里这个 P105 镜像和公开分析过的 Apple 内部 diag 是同一套架构。

## 4. 具体是什么年代的什么构建

- 编译日期：**2012-09-14**。
- 构建环境：Apple BuildEng，`build@ipod-mac-bld19.apple.com`。
- 构建目标：`P105diag`。
- 板级：P105AP / iPad2,5（iPad mini 1 Wi-Fi）。
- 源码项目：`anbu_p105_osx_218`、`greatdane_p105_osx_205`。
- 这比 iPad mini 1 发布（2012-10-23）早几周，属于 **iOS 6.0 时期的内部 NonUI / 工厂诊断构建**。它不是零售 iOS 的一部分，而是被单独抽出来的 diag 镜像。

Apple Wiki 记录了 iPad mini 1 的 iOS 6.0 NonUI 构建：

- `SundanceTaosTianshan 10A63970m`
- `SundanceTaosTianshan 10A63970v`
- `SundanceTaosTianshan 10A63971b`
- 以及更早/变体（10A378、10A62990f 等）

`10A63971b` 有公开的 1.68 GB dump（ApplIntrnl 页面：[6.0_10A63971b_NonUI_P105AP_Unknown](https://applintrnl.app/dumps/iOS/6.x/6.0_10A63971b_NonUI_P105AP_Unknown)）。它的构建时间、P105 工厂系统都和这个 diag 对得上。但我没有下载那 1.68 GB 镜像逐字节比较，`purpleSLIVER.app` 本身也没有写这个 diag 的出处，所以只能说是**极可能来自 iPad mini 1 的这批 6.0 NonUI/factory 固件**，不能凭现有信息钉死是具体哪一版。

## 5. 和 N78（iPod touch 5）的关系

我对 183 个模块全部解压后做了字符串搜索：

- **大多数模块**的构建路径都是 `P105diag` / `anbu_p105_osx_218` / `greatdane_p105_osx_205`。
- `N78` / `n78ap` 只出现在少数通用模块里：
  - `EmbeddedDeviceMap.macho`（索引 176）：Anbu 的通用设备表，里面列了 `n78ap` / `iPod5,1`，也列了 A4/A5 时代的很多设备。这是通用代号表，不是 N78 专用驱动的证据。
  - `CS42L81.macho`（索引 139，Cirrus Logic CS42L81 音频 Codec 驱动）：会检查 BoardID，对比 `P105` 和 `N78`，据此设置 Class H 控制模式。
  - `ImageProcessorDriver.macho`（索引 179）：一个板级表里出现 `N78` 和 `P105`，同时里面有大量 `nandfs:\AppleInternal\Diags\ISP\P105\...` 的 ISP 固件路径。
- 没有找到 N78 专用的 diag 资源路径（例如 `/Diags/ISP/N78/...`），也没有找到 N78 专用版本的 `DiagShell` / `DiagUI` / 测试模块。

因此更准确的说法是：

> `diag.p105` 是 **P105diag 构建**，但 Anbu 层是跨设备代码库，里面保留了一些 N78 的板级分支和设备名。它比“完全只有 P105 名字的二进制”要接近 N78 一点，但这不等于它已经适配 N78 的显示、触摸、PMU、充电、传感器等整套硬件。它是否能在 N78 上跑起来，仍然要靠实机测试。

如果 iBSS/iBEC 都成功但屏幕不紫，最可能卡住的就是这个 P105 的 EFI 诊断环境初始化 N78 硬件时失败了。

## 6. 如果你要找一个真正的 N78 diag

Apple Wiki 的 NonUI 列表还记录了 iPod touch 5（N78AP）的 iOS 6.0 工厂构建：

- `SundanceJade 10A13910b`
- `Sundance 10A219`
- `SundanceYabuli 10A3248b`
- `Sundance 10A351`

这些构建的完整 dump 如果找得到，里面的 `diag.img4` 或 `/AppleInternal/Diags` 才是 N78 专用的 diag 来源。N78 和 P105 同为 S5L8942（A5R2），但不能直接假设 P105 的 diag 能通用。

## 7. 我是怎么拆的（可复核）

1. 读 IMG3 头，DATA 位于文件偏移 `0x40`，长度 `0x300000`。
2. 在 DATA 中搜索 EFI 固件卷：文件偏移 `0x440` 有 `_FVH`，FFS1 GUID `7a9354d9-0468-444a-81ce-0bf617d890df`。
3. 用 FFS1 的 24 字节文件头枚举文件；每个 DRIVER/APPLICATION/DXE_CORE 模块的 file body 在偏移 `0x10` 是 Tiano 压缩流，`body[0x08:0x0C]` 是解压后的长度。
4. 用 Tiano 解压（`uefi_firmware` 的 `efi_compressor.TianoDecompress`）得到 EFI section，里面是 ARM PE32 / TE 模块。
5. 对解压后的 183 个模块做字符串检索，查找 `syscfg`、`SrNm`、`GreatDane`、`Anbu`、`P105`、`N78` 等以及构建路径。

参考：

- NyanSatan, [Booting diags from iBoot recovery shell](https://nyansatan.github.io/boot-diags/)
- The Apple Wiki, [NonUI builds](https://theapplewiki.com/wiki/NonUI)（iPad mini / iPod touch 5 条目）
- The Apple Wiki, [SundanceTaosTianshan 10A63971b](https://theapplewiki.com/wiki/SundanceTaosTianshan_10A63971b)
- Raccoon Security, [Играем с огнем: запускаем произвольный код на девелоперском iPhone 7](https://habr.com/ru/company/ntc-vulkan/blog/482032/)（公开 D10 diag 的同架构分析）
