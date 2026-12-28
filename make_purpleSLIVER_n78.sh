#!/bin/bash
set -euo pipefail

PKG="$(cd "$(dirname "$0")" && pwd)"
SRC="${1:-/Applications/purpleSLIVER.app}"
DST="${2:-$HOME/Applications/purpleSLIVER-n78.app}"

if [ ! -d "$SRC/Contents/Resources/Master" ]; then
    echo "找不到源 app: $SRC"
    exit 1
fi
if [ -e "$DST" ]; then
    echo "目标已存在，先移走它: $DST"
    exit 1
fi

mkdir -p "$(dirname "$DST")"
cp -R "$SRC" "$DST"

# The app's "iPad mini 1" A5 flow reads these three paths.
cp "$PKG/iBSS.n78ap.patched" "$DST/Contents/Resources/Master/newipwndfu/gdyskdhhfdgddas"
cp "$PKG/iBEC.n78ap.patched.img3" "$DST/Contents/Resources/Master/kdsfhsddsajf/hfilusasjfusdds"
cp "$PKG/diag-N78.img3" "$DST/Contents/Resources/Master/kdsfhsddsajf/difugufjfjjsrqlda"

xattr -cr "$DST" 2>/dev/null || true

echo "已创建: $DST"
echo "原来的 purpleSLIVER.app 没有被改动。"
echo "打开新 app，走 A5 / iPad mini 1 的紫色模式流程即可（它实际发送的是 N78 的 iBSS/iBEC/diag）。"
echo "注意：这个 N78 包没有在真实 iPod touch 5 上测试过。"
