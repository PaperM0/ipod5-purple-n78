# Provenance / 脱敏推导记录

这份文件记录 N78（iPod touch 5）两件镜像的推导过程，供任何人复核。它是脱敏版本：不包含聊天截图、对方账号名、本机路径、令牌/凭据，也不包含与本项目无关的个人信息。

## 输入

1. 一份用户提供的本地压缩包，内含两个 app 包：
   - `MagicCFG.zip`（只检查过；这次生成 N78 镜像没有使用它的 bootchain）
   - `purpleSLIVER.zip`（A5 参照来源）
2. `purpleSLIVER.app` 里 iPad mini 1 的 A5 紫屏三件套：
   - `Master/newipwndfu/gdyskdhhfdgddas`（iBSS，raw）
   - `Master/kdsfhsddsajf/hfilusasjfusdds`（iBEC，IMG3）
   - `Master/kdsfhsddsajf/difugufjfjjsrqlda`（diag，IMG3）
3. Apple 公开的 iOS 6.0（10A406）IPSW：
   - `iPad2,5`（iPad mini 1）的 `iBSS.p105ap.RELEASE.dfu`、`iBEC.p105ap.RELEASE.dfu`
   - `iPod5,1`（iPod touch 5）的 `iBSS.n78ap.RELEASE.dfu`、`iBEC.n78ap.RELEASE.dfu`
4. 公开的固件解密 key/IV：The Apple Wiki 的 Sundance 10A406 页面（`iPad2,5` 与 `iPod5,1`）。
5. 原理与命令说明：
   - NyanSatan, *Booting diags from iBoot recovery shell*（2019-04-19）
   - The Apple Wiki：`diags (iBoot command)`、`IBSS commands`、`DCSD Cable`

## 步骤（2026-12-22 至 2026-12-23）

1. 解出用户提供的包；确认 `purpleSLIVER.app` 的 A5 流程里有 P105 的三件套。`purpleSLIVER.app` 自带的设备文件里没有 N78/iPod5,1 的 iBSS/iBEC/diag。
2. 用公开 key/IV 解密公开 P105 6.0 的 iBSS/iBEC DATA，与 `purpleSLIVER.app` 里的 P105 三件套逐字节比较。
3. 找到参考包相对 P105 原版的补丁：
   - iBSS `0x69e4`：`ff f7 a0 fd` → `00 20 18 60`
   - iBEC `0x10bc`：`00` → `05`（`movs r0,#0` → `movs r0,#5`，BOOT_DIAGS）
   - iBEC `0x1b078`：`ff f7 42 fc` → `00 20 18 60`
   - iBEC `0x1ba40`：`05 f0 74 fb` → `01 20 01 20`
   - iBEC 删除两个 KBAG（合计 204 字节），重建 IMG3 的头部大小和 `shsh_offset`
4. 用原版 P105 6.0 镜像按上述补丁重新生成 iBSS/iBEC；结果与 `purpleSLIVER.app` 里的参考文件**逐字节一致**。这是方法验证。
5. 解密公开 N78 6.0 的 iBSS/iBEC DATA：
   - iBSS DATA 69,632 字节；iBEC DATA 274,432 字节
   - 用上下文匹配定位 N78 的等价补丁位置：iBSS `0x60ec`、iBEC `0x10bc` / `0x1a780` / `0x1b148`
6. 对 N78 应用同语义补丁，删除 iBEC 的两个 KBAG，重建 IMG3（`full_size 276,964 → 276,760`，`data_size 276,944 → 276,740`，`shsh_offset 274,808 → 274,604`）。产出 `iBSS.n78ap.patched` 与 `iBEC.n78ap.patched.img3`。
7. `diag.p105` 直接来自 `purpleSLIVER.app` 的 P105 diag，没有 N78 专用 diag；整包未在真实 iPod touch 5 上测试。它的镜像内容分析见 [DIAG_ANALYSIS.md](DIAG_ANALYSIS.md)。
8. 将 `purpleSLIVER.app` 里用到的工具抽到 `tools/`：`newipwndfu/`、`irecovery2`；之后仓库改为公开、MIT 许可，并加上 UNTESTED 警告和第三方说明。

## 校验值

| 文件 | 大小 | SHA-256 |
|---|---:|---|
| `iBSS.n78ap.patched` | 69,632 | `6257217f5563842f482d1da2d8095587d3ef50926828d20ee13041da399a0a94` |
| `iBEC.n78ap.patched.img3` | 276,760 | `b8237311862c26fefe15e4b4c3472201657d52e75b810c66a14f4c6bb7917e09` |
| `diag.p105` | 3,145,792 | `4ac6e10fe0550c2829bd221f262973451f310c2ab511dec34a24e35c59672b25` |

## 关于来源的说明

- 这份记录描述的是 **N78 镜像如何由公开 Apple IPSW 推导出来**。`purpleSLIVER.app` 里原本没有 N78 的 iBSS/iBEC/diag。
- P105 的参考三件套来自用户提供的 `purpleSLIVER.zip`。
- 据项目作者说明，外部争议中被提到的“解密文件”属于另一款收费软件的破解产物，与本仓库的输入及产物无关；本仓库没有使用或包含那个文件。
- 本次推导没有使用任何付费卖家工具里的文件。聊天记录、截图、对方账号名及本机路径没有收录在此仓库。
- 以上是可复核的技术记录，不是对任何第三方所有权争议的法律判断。
