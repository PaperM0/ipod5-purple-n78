# 紫屏模式原理 / Booting Diags on A5

这份文档把「紫屏模式」的进入原理、iPad mini 1 参考包的补丁，以及 iPod touch 5 (N78AP) 的推导过程写清楚。状态：**未在真机上测试**，见 [README.md](README.md)。

相关资料：

- NyanSatan, [Booting diags from iBoot recovery shell](https://nyansatan.github.io/boot-diags/) (2019-04-19)
- The Apple Wiki: [diags (iBoot command)](https://theapplewiki.com/wiki/Diags_(iBoot_command))、[IBSS commands](https://theapplewiki.com/wiki/IBSS_commands)、[DCSD Cable](https://theapplewiki.com/wiki/DCSD_Cable)
- The Apple Wiki: [Keys:Sundance 10A406 (iPod5,1)](https://theapplewiki.com/wiki/Keys:Sundance_10A406_(iPod5,1))、[Keys:Sundance 10A406 (iPad2,5)](https://theapplewiki.com/wiki/Keys:Sundance_10A406_(iPad2,5))

## 1. 紫屏是什么

「紫屏模式」是维修圈的叫法。它不是普通 iOS 的一个隐藏开关，也不是屏幕故障，而是让设备运行 Apple 的内部 **Diags** 诊断环境。

Diags 被加载到内存并运行后，屏幕可能变成紫色、蓝色、黄色等纯色（所以叫紫屏）；同时 Diags 可以通过串口提供诊断 shell，里面有读写 **SysCfg** 的命令。SysCfg 里包含序列号、Wi‑Fi/蓝牙 MAC、机身颜色等底层配置；`syscfg add SrNm ...` 就是改序列号这条路径。

这些都是内存里的临时状态，重启就没了；每次都要重新用漏洞引导。

## 2. 启动链

正常来说，A5 设备的引导大致是：

```text
Bootrom -> iBSS -> iBEC / iBoot -> 加载 DeviceTree、内核等 -> iOS
```

紫屏流程不加载 iOS，而是：

```text
checkm8-a5 打进 pwned DFU
        |
        v
iBSS（第一阶段；本包用 unpacked 镜像，ipwndfu -l 发送）
        |
        v
iBEC（第二阶段 iBoot / recovery；irecovery2 -f 发送）
        |
        v
通过 recovery shell 发送 diag 镜像（/send）
        |
        v
执行 go，让 iBoot 以 BOOT_DIAGS 目标跳进 diag
        |
        v
Diags 运行，屏幕变色；DCSD 串口上 syscfg 命令可用
```

本包里对应的三件东西：

| 阶段 | 本包文件 | 作用 |
|---|---|---|
| iBSS | [`iBSS.n78ap.patched`](iBSS.n78ap.patched) | 第一阶段引导，由 `ipwndfu -l` 加载 |
| iBEC | [`iBEC.n78ap.patched.img3`](iBEC.n78ap.patched.img3) | 第二阶段 iBoot，带 `go` 跳转补丁 |
| diag | [`diag-N78.img3`](diag-N78.img3) | N78 专用诊断镜像（10A219 工厂系统） |

已经打进设备内存的 `iBSS`/`iBEC` 来自 `checkm8-a5` 之后的 pwned DFU 状态；`checkm8-a5` 本身由 Arduino、Pico 等硬件完成，不包含在这个包里。

## 3. 为什么需要 `go` 补丁

`diags` 本来是 iBoot 的加载目标之一。传统上有两种加载方式：

- iBoot shell 里的 `diags` 命令；
- 把 `boot-command` 设成 `diags`，再把 diag 镜像放到文件系统或 NOR/NAND 里。

但 RELEASE 融合的 iBoot：

- 从 iOS 3.1 起移除了 shell 里的 `diags` 命令（DEVELOPMENT / 工厂 iBoot 里仍可能存在）；
- `boot-command` 路线还在，但需要先补签名检查、把 `boot-command` 固定到 diags、把镜像放进文件系统并设置 `diags-path` 等，步骤很多。

更方便的是 recovery shell 路线：直接用 `/send` 把 diag 镜像送进内存，再用 `go` 跳过去。但 stock iBoot 的 `go` 走 `prepare_and_jump()` 时传给它的 boot target 是 `BOOT_UNKNOWN` (0)，不是 diag。一个 diag 镜像用 boot target 0 跳过去，常见结果就是黑屏。

NyanSatan 的文章给出的关键补丁是：iBoot 的 `prepare_and_jump(enum boot_target boot, void *ptr, void *arg)` 中，diag 对应：

```text
BOOT_UNKNOWN = 0
BOOT_HALT    = 1
BOOT_IBOOT   = 2
BOOT_DARWIN  = 3
BOOT_DARWIN_RESTORE = 4
BOOT_DIAGS   = 5
```

把 `go` 命令处理函数里的 `movs r0, #0` 改成 `movs r0, #5`（Thumb 机器码 `00 20` -> `05 20`），再补掉签名检查，发送 Image3 格式的 diag 镜像后执行 `go`，就能进入 diags。

我们在这个包里匹配到的那处补丁正是它：**iBEC 偏移 `0x10bc`，`00` -> `05`**。

参考包里另外还有三处改动，性质是配套的校验/权限检查补丁（把 BL 调用改成返回固定值），具体函数名没有做符号级确认。它们的字节改动见下一节。

## 4. 参考包：iPad mini 1（P105）三件套

从用户提供的 `purpleSLIVER.app` 的 `Master` 目录里抽出的 A5 成品包：

| 文件（app 内） | 大小 | 说明 |
|---|---:|---|
| `newipwndfu/gdyskdhhfdgddas` | 73,728 | iBSS，raw（未包 IMG3）；字符串 `iBSS for p105ap`，`iBoot-1537.4.19` |
| `kdsfhsddsajf/hfilusasjfusdds` | 280,856 | iBEC，IMG3，type `ibec`；`iBEC for p105ap`，`iBoot-1537.4.19`；无 KBAG |
| `kdsfhsddsajf/difugufjfjjsrqlda` | 3,145,792 | diag，IMG3，type `diag`；`Anbu P105_osx...` / `GreatDane P105_osx...` |

用 iPad mini 1 的公开 iOS 6.0 (10A406) IPSW 里的 `iBSS.p105ap.RELEASE.dfu` / `iBEC.p105ap.RELEASE.dfu`，按 The Apple Wiki 给出的 key/IV 做 AES-256-CBC 解密，再和参考包逐字节比较，得到参考包相对原版的补丁：

| 位置 | 原版 | 参考包 | 说明 |
|---|---|---|---|
| iBSS `0x69e4` | `ff f7 a0 fd` | `00 20 18 60` | BL 改为 `movs r0,#0; str r0,[r3]`（配套检查补丁） |
| iBEC `0x10bc` | `00` | `05` | `movs r0,#0` -> `movs r0,#5`，diag boot target |
| iBEC `0x1b078` | `ff f7 42 fc` | `00 20 18 60` | 配套检查补丁 |
| iBEC `0x1ba40` | `05 f0 74 fb` | `01 20 01 20` | BL 改为 `movs r0,#1; movs r0,#1`（配套检查补丁） |
| iBEC IMG3 | 含两个 KBAG 元素 | 删除两个 KBAG | 76 + 128 = 204 字节；头部 full_size / data_size / shsh_offset 同步重建 |

验证：用原版 P105 6.0 的 iBSS/iBEC，按上表打补丁并删除 KBAG 重建 IMG3，得到的文件与参考包里的 iBSS/iBEC **逐字节一致**。这说明这套拆分和重建方法是对的。

## 5. 改到 iPod touch 5（N78AP）

iPod touch 5 和 iPad mini 1 都是 S5L8942（A5R2），但不是同一个板型：iPod5,1 是 N78AP，iPad2,5 是 P105AP。所以不能直接拿 P105 的 iBSS/iBEC 当 N78 用；需要从 N78 的原版镜像出发重新打同样的补丁。

原版来源：Apple 公开的 iPod touch 5 iOS 6.0 (10A406) IPSW：

- `Firmware/dfu/iBSS.n78ap.RELEASE.dfu`：文件 72,164 字节，解密后的 DATA 69,632 字节，`iBoot-1537.4.19`
- `Firmware/dfu/iBEC.n78ap.RELEASE.dfu`：文件 276,964 字节，解密后的 DATA 274,432 字节，`iBoot-1537.4.19`
- 解密 key/IV（AES-256-CBC，来自 The Apple Wiki）：

```text
iBSS  key = 79f108a92abc6372e38714efed99a6e0b2e1aaa50e3cc5dc757a1d82742e5e91
       iv  = cbd8275e47602dea2eb26e5e02d6a614
iBEC  key = d1eada98653efbf6375f1cb8d1e786fd4f7facf8b779a911dff87752deb97f93
       iv  = 262359a05e82a6bed3f2fdea1bc7bdf9
```

N78 和 P105 的代码偏移不同，所以用上下文匹配找到对应位置，打上相同语义的补丁：

| 位置（N78） | 原版 | 本包 | 对应 P105 位置 |
|---|---|---|---|
| iBSS `0x60ec` | `ff f7 a0 fd` | `00 20 18 60` | `0x69e4` |
| iBEC `0x10bc` | `00` | `05` | `0x10bc` |
| iBEC `0x1a780` | `ff f7 42 fc` | `00 20 18 60` | `0x1b078` |
| iBEC `0x1b148` | `05 f0 6a fb` | `01 20 01 20` | `0x1ba40` |

重建 iBEC IMG3 时删除两个 KBAG 元素，并重算头部：原始 `full_size=276,964` -> `276,760`，`data_size=276,944` -> `276,740`，`shsh_offset=274,808` -> `274,604`；`VERS` / `SEPO` / `CHIP` / `BORD` / `SHSH` / `CERT` 保留 N78 原版内容。

最终文件：

| 文件 | 大小 | SHA-256 |
|---|---:|---|
| `iBSS.n78ap.patched` | 69,632 | `6257217f5563842f482d1da2d8095587d3ef50926828d20ee13041da399a0a94` |
| `iBEC.n78ap.patched.img3` | 276,760 | `b8237311862c26fefe15e4b4c3472201657d52e75b810c66a14f4c6bb7917e09` |
| `diag-N78.img3` | 2,031,680 | `1694da109a2f9f727c4957dabe8f831964d382c61924899290dbd4a6fa0eeb27` |

### 测试状态与剩余问题

N78 专用 diag 已经换进来了：`diag-N78.img3` 来自 iPod touch 5 的 10A219 工厂系统。iBSS/iBEC 的补丁做过逐字节验证，diag 镜像里的版本标记和资源路径也都是 N78diag。**但整包还没有在真实 iPod touch 5 上测试过**；剩下的问题就是把这套 N78 iBSS/iBEC + N78 diag 在零售 N78 硬件上跑一遍。

详细拆解见 [DIAG_ANALYSIS.md](DIAG_ANALYSIS.md)：它是 N78diag 的 Anbu + GreatDane EFI FFS1 固件卷，包含 `DiagShell`、`DiagUI`、`TestSystemConfig` 等 170 个 EFI 模块，ISP 资源路径已经是 `ISP\N78`。

## 6. 执行流程和工具

参考 purpleSLIVER 的 A5 流程，我们的脚本是：

1. 硬件先通过 checkm8-a5 把设备送进 pwned DFU（USB ID 里应有 `PWND:[CHECKM8]`）。
2. `tools/newipwndfu/ipwndfu -l iBSS.n78ap.patched`：加载 unpacked iBSS。
3. `tools/irecovery2 -f iBEC.n78ap.patched.img3`：加载 iBEC。
4. 按参考 app 的流程等待设备重新枚举（断开、等待 5 秒、重新连接）。
5. 用 `irecovery2 -s` 的 recovery shell 发送 `diag-N78.img3`，再发 `go`，然后退出 shell。

NyanSatan 的文章在发送 diag 后显式发 `go`。`purpleSLIVER.app` 的参考命令其实是 `/send ...\ngo\n/exit`，我们的脚本同样在 `/send` 之后发 `go`。`go` 不能省：它负责让 iBoot 以 BOOT_DIAGS 目标跳转。

成功时设备屏幕会变成紫色/蓝色/黄色等纯色；diag 有看门狗，时间到会自动重启回系统（相关 iPad 3 测试里约 5 分钟），所以要提前接好 DCSD 工程线，在 9600 8N1 串口上操作：

```text
syscfg list
syscfg print SrNm
syscfg add SrNm <新的序列号>
```

修改前先 `syscfg list` / `syscfg print SrNm` 等备份原值。只用于你自己的设备。

## 7. 许可和第三方

本仓库原创脚本、文档和补丁笔记采用 MIT License；第三方工具（`tools/newipwndfu` 是 GPLv3，`tools/irecovery2` 是原包预编译二进制）以及 Apple 固件仍归各自的原作者/权利人，详见 [NOTICE.md](NOTICE.md)。公开 Apple 内部固件有 DMCA / 下架风险。
