#!/bin/bash
set -euo pipefail

PKG="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$PKG/tools"
IPWNDFU_DIR="$TOOLS/newipwndfu"
IRECOVERY2="$TOOLS/irecovery2"

for f in iBSS.n78ap.patched iBEC.n78ap.patched.img3 diag-N78.img3; do
    if [ ! -f "$PKG/$f" ]; then
        echo "缺少文件: $PKG/$f"
        exit 1
    fi
done
if [ ! -f "$IPWNDFU_DIR/ipwndfu" ] || [ ! -f "$IRECOVERY2" ]; then
    echo "缺少工具: tools/newipwndfu/ipwndfu 或 tools/irecovery2"
    exit 1
fi

# Keep the copied tools runnable after unzipping/git clone on macOS.
xattr -cr "$TOOLS" 2>/dev/null || true
chmod +x "$IPWNDFU_DIR/ipwndfu" "$IRECOVERY2" 2>/dev/null || true

if [ ! -x /usr/local/bin/python ]; then
    echo "警告: /usr/local/bin/python 不存在。ipwndfu 需要 Python 2.7；"
    echo "      如果你之前能跑 purpleSLIVER 的 A5 流程，这个环境应该已经装好了。"
fi

WORK="$PKG"
case "$PKG" in
    *" "*)
        WORK="$(mktemp -d /tmp/n78purple.XXXXXX)"
        cp "$PKG/iBSS.n78ap.patched" "$PKG/iBEC.n78ap.patched.img3" "$PKG/diag-N78.img3" "$WORK/"
        echo "路径含空格，已复制到无空格临时目录: $WORK"
        ;;
esac

echo "=== iPod touch 5 (N78AP) purple boot (standalone) ==="
echo "WARNING: UNTESTED on a real iPod touch 5. Use at your own risk."
echo "前提：设备已经用 checkm8-a5（Arduino/Pico）进入 pwned DFU。"
echo "前两步和发送 diag 用普通 USB 线，进入紫色模式后再换 DCSD/工程线做串口读写。"
echo

read -r -p "按回车发送 iBSS ... " _
cd "$IPWNDFU_DIR"
./ipwndfu -l "$WORK/iBSS.n78ap.patched"
sleep 2

read -r -p "按回车发送 iBEC ... " _
cd "$WORK"
"$IRECOVERY2" -f "$WORK/iBEC.n78ap.patched.img3"
sleep 2

echo
echo "现在断开设备，等 5 秒，再重新接上。"
read -r -p "重新接好后按回车发送 N78 diag 并执行 go（目标：进入紫色模式）... " _
printf '/send diag-N78.img3\ngo\n/exit\n' | "$IRECOVERY2" -s

echo
echo "完成。设备应在 5-10 秒内显示紫色/蓝色/黄色等单色屏。"
echo "注意：diag 有看门狗，时间到会自动重启回正常系统。"
echo "然后用 DCSD 工程线 + 9600 8N1 串口操作 SysCfg："
echo "  syscfg list"
echo "  syscfg print SrNm"
echo "  syscfg add SrNm <新序列号>"
echo "修改前务必先备份原 SysCfg。"
